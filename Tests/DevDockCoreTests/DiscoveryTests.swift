import DevDockCore
import Foundation
import Testing

struct DiscoveryTests {
    private func withFolder(_ files: [String: String], verify: (URL) throws -> Void) throws {
        let manager = FileManager.default
        let root = manager.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try manager.createDirectory(at: root, withIntermediateDirectories: true)
        defer { try? manager.removeItem(at: root) }
        for (path, contents) in files {
            let file = root.appendingPathComponent(path)
            try manager.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
            try Data(contents.utf8).write(to: file)
        }
        try verify(root)
    }

    @Test(arguments: ["pnpm-lock.yaml", "bun.lockb", "bun.lock", "yarn.lock", "package-lock.json"])
    func packageScripts(lock: String) throws {
        let package = #"{"scripts":{"dev":"touch marker","start":"x","preview":"x","serve":"x","test":"x"}}"#
        try withFolder([lock: "fixture", "package.json": package]) { folder in
            let manager = lock == "package-lock.json" ? "npm" : String(lock.prefix { $0 != "-" && $0 != "." })
            let result = ProjectDiscovery(root: folder)
            let expected = ["dev", "start", "preview", "serve"].map { "\(manager) run \($0)" }
            #expect(result.rules.map(\.command) == expected)
            var edited = try #require(result.rules.first)
            edited.command = "npm run test"
            let project = try result.reviewed(name: "Edited", rules: [edited])
            #expect(project.services == [edited])
            #expect(!FileManager.default.fileExists(atPath: folder.appendingPathComponent("marker").path))
            edited.command = "server --port {PORT}"
            #expect(throws: ManifestError.invalidService(1)) {
                try result.reviewed(name: "Edited", rules: [edited])
            }
        }
    }

    @Test func pythonEnvironments() throws {
        let files = ["requirements.txt": "uvicorn[standard]\nFlask>=1.0", "pyproject.toml": "streamlit = \"*\"",
                     ".venv/bin/uvicorn": "fixture", "manage.py": "fixture", "app.py": "fixture"]
        try withFolder(files) { folder in
            let rules = ProjectDiscovery(root: folder).rules
            #expect(rules.map(\.name) == ["Django", "ASGI", "Flask", "Streamlit"])
            #expect(rules.first { $0.name == "ASGI" }?.resolvedCommand() == ".venv/bin/uvicorn app:app --port 8000")
        }
        try withFolder(["pyproject.toml": "dependencies = [\"fastapi\"]", "main.py": "fixture"]) { folder in
            let command = ProjectDiscovery(root: folder).rules.first?.command
            #expect(command == "python3 -m fastapi dev main.py --port {PORT}")
        }
        try withFolder([".venv/bin/python": "fixture", "main.py": "fixture"]) { folder in
            #expect(ProjectDiscovery(root: folder).rules.first?.command == ".venv/bin/python main.py")
        }
    }

    @Test func declaredLocalScripts() throws {
        let metadata = """
        [project.scripts]
        cli = "module:start"
        missing = "module:other"
        "unsafe;exec" = "module:unsafe"
        """
        try withFolder(["pyproject.toml": metadata, ".venv/bin/cli": "fixture",
                        ".venv/bin/unsafe;exec": "fixture"]) { folder in
            #expect(ProjectDiscovery(root: folder).rules.map(\.command) == [".venv/bin/cli"])
        }
    }

    @Test func swiftOnlyProposesLiteralTargetNames() throws {
        let swift = """
        // .executableTarget(name: "Comment"),
        .executableTarget(
            name: "Working-CLI", dependencies: []),
        .executableTarget(name: "$(touch marker)"),
        .target(name: "Library"),
        .executableTarget(name: "Next")
        """
        try withFolder(["Package.swift": swift]) { folder in
            let result = ProjectDiscovery(root: folder)
            #expect(result.rules.map(\.command) == ["swift run Working-CLI", "swift run Next"])
        }
    }

    @Test(arguments: ["compose.yaml", "docker-compose.yml"])
    func composePorts(filename: String) throws {
        let yaml = """
        services:
          web:
            ports:
              - "127.0.0.1:8080:80"
              - 8080:80
              - 5432
              - "53:53/udp"
              - target: 443
                published: "8443"
                protocol: tcp
              - target: 80
                published: "8088"
                protocol: udp
            volumes:
              - 9000:9001
          worker:
            ports: ["5555:5555/tcp", "6666:6666"]
        """
        try withFolder([filename: yaml]) { folder in
            let result = ProjectDiscovery(root: folder)
            #expect(result.composePorts == [8080, 8443, 5555, 6666])
            #expect(result.rules.first?.defaultPort == 8080)
            #expect(result.rules.first?.canOverridePort == false)
        }
    }

    @Test func skipLinkedAndMalformedInputs() throws {
        let package = #"{"scripts":{"start":"unused"}}"#
        let files = ["original/package.json": package, "copy/package.json": "{",
                     "swift": #".executableTarget(name: "App")"#]
        try withFolder(files) { root in
            let manager = FileManager.default
            try manager.createSymbolicLink(at: root.appendingPathComponent("alias"),
                                           withDestinationURL: root.appendingPathComponent("original"))
            try manager.createSymbolicLink(at: root.appendingPathComponent("copy/Package.swift"),
                                           withDestinationURL: root.appendingPathComponent("swift"))
            let scan = WorkspaceScan(roots: [root], excluding: [])
            #expect(scan.discoveries.map(\.root.lastPathComponent) == ["copy", "original"])
            #expect(scan.discoveries.first?.rules.isEmpty == true)
        }
    }

    @Test func uniqueUntrackedProjects() throws {
        let files = ["alpha/known/.git/HEAD": "fixture", "beta/web/package.json": "{}",
                     "alpha/app/.git": "gitdir: ../fixture", "beta/notes/readme": "fixture"]
        try withFolder(files) { folder in
            let alpha = folder.appendingPathComponent("alpha")
            let beta = folder.appendingPathComponent("beta")
            let missing = folder.appendingPathComponent("missing")
            let scan = WorkspaceScan(roots: [alpha, beta, alpha, missing],
                                     excluding: [alpha.appendingPathComponent("known").path])
            #expect(scan.discoveries.map(\.root.lastPathComponent) == ["app", "web"])
            #expect(scan.unreadable == [missing])
            #expect(scan.trackedCount == 1)
        }
    }

    @Test func nodePortInferenceAndScriptPreviews() throws {
        let package = """
        {"scripts":{"dev":"vite","start":"next start -p 4040",\
        "preview":"astro preview","serve":"PORT=9090 node app.js"}}
        """
        try withFolder(["package.json": package]) { folder in
            let discovery = ProjectDiscovery(root: folder)
            #expect(discovery.stacks == ["Node"])
            #expect(discovery.rules.map(\.defaultPort) == [5173, 4040, 4321, 9090])
            let devRule = try #require(discovery.rules.first)
            #expect(discovery.scriptPreviews[devRule.id] == "vite")
        }
    }

    @Test func manifestDiscoveryTakesPrecedence() throws {
        let manifest = """
        {
          "schemaVersion": 1,
          "name": "Custom App",
          "services": [
            { "name": "API", "command": "python3 app.py", "port": 8081 }
          ]
        }
        """
        let package = #"{"scripts":{"dev":"vite"}}"#
        try withFolder(["devdock.json": manifest, "package.json": package]) { folder in
            let discovery = ProjectDiscovery(root: folder)
            #expect(discovery.usedManifest == true)
            #expect(discovery.manifestName == "Custom App")
            #expect(discovery.stacks == ["Manifest"])
            #expect(discovery.rules.map(\.name) == ["API"])
            #expect(discovery.rules.first?.defaultPort == 8081)
        }
    }

    @Test func monorepoSubfolderDiscovery() throws {
        let files = [
            "fullstack/frontend/package.json": #"{"scripts":{"dev":"vite --port 5174"}}"#,
            "fullstack/backend/requirements.txt": "fastapi\nuvicorn",
            "fullstack/backend/main.py": "app = None"
        ]
        try withFolder(files) { root in
            let scan = WorkspaceScan(roots: [root], excluding: [])
            #expect(scan.discoveries.map(\.root.lastPathComponent) == ["fullstack"])
            let discovery = try #require(scan.discoveries.first)
            #expect(discovery.stacks == ["Node", "Python"])
            #expect(discovery.rules.map(\.name) == ["frontend: dev", "backend: ASGI"])
            #expect(discovery.rules.map(\.relativeWorkingDirectory) == ["frontend", "backend"])
            #expect(discovery.rules.map(\.defaultPort) == [5174, 8000])
        }
    }

    @Test func nestedComposeAndMakefileDiscovery() throws {
        let files = [
            "edge-app/infrastructure/docker-compose.yml": "services:\n  db:\n    ports:\n      - \"5432:5432\"\n",
            "edge-app/Makefile": "infra-up:\n\tdocker compose up -d\nserver:\n\tpython main.py\n"
        ]
        try withFolder(files) { root in
            let discovery = ProjectDiscovery(root: root.appendingPathComponent("edge-app"))
            #expect(discovery.stacks.contains("Docker"))
            #expect(discovery.stacks.contains("Make"))
            #expect(discovery.rules.contains {
                $0.command == "docker compose -f infrastructure/docker-compose.yml up -d" && $0.kind == .job
            })
            #expect(discovery.rules.contains { $0.command == "make infra-up" && $0.kind == .job })
            #expect(discovery.rules.contains { $0.command == "make server" && $0.kind == .service })
        }
    }
}
