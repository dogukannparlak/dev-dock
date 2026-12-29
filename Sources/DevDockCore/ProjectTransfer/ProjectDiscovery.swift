import Foundation

/// Adaylar yalnızca dosya verisinden üretilir. Paket yöneticisi veya kabuk çağrılmaz.
public struct ProjectDiscovery: Sendable {
    public let root: URL
    public let rules: [ServiceRule]
    public let composePorts: [Int]
    public static let composeNames = ["compose.yaml", "compose.yml", "docker-compose.yaml", "docker-compose.yml"]
    static let markers = composeNames + [
        ".git", "package.json", "Package.swift", "pyproject.toml", "requirements.txt", "manage.py", ".venv"
    ]

    public init(root: URL) {
        let folder = Folder(root: root.standardizedFileURL.resolvingSymlinksInPath())
        self.root = folder.root
        var suggestions = folder.nodeRules() + folder.pythonRules() + folder.swiftRules()
        if let compose = Self.composeNames.lazy.compactMap(folder.read).first {
            composePorts = ComposePorts.parse(compose)
            suggestions.append(ServiceRule(name: "Compose", command: "docker compose up",
                                           defaultPort: composePorts.first, injectPort: false))
        } else {
            composePorts = []
        }
        rules = suggestions
    }

    public func reviewed(name: String, rules: [ServiceRule]) throws -> ProjectDefinition {
        let manifest = ProjectManifest(schemaVersion: 1, name: name, services: rules.map(ManifestService.init))
        return try ProjectImportPlan(manifest: manifest, root: root, existing: nil).project
    }

    private struct Package: Decodable { let scripts: [String: String] }

    private struct Folder {
        let root: URL

        func exists(_ name: String) -> Bool {
            FileManager.default.fileExists(atPath: root.appendingPathComponent(name).path)
        }

        func read(_ name: String) -> String? {
            let url = root.appendingPathComponent(name)
            guard let info = try? url.resourceValues(forKeys: [.isRegularFileKey, .isSymbolicLinkKey]),
                  info.isRegularFile == true, info.isSymbolicLink == false,
                  let file = try? FileHandle(forReadingFrom: url) else { return nil }
            defer { try? file.close() }
            guard let data = try? file.read(upToCount: ProjectManifest.maximumBytes + 1),
                  data.count <= ProjectManifest.maximumBytes else { return nil }
            return String(data: data, encoding: .utf8)
        }

        func nodeRules() -> [ServiceRule] {
            guard let text = read("package.json"),
                  let package = try? JSONDecoder().decode(Package.self, from: Data(text.utf8)) else { return [] }
            let locks = [("pnpm-lock.yaml", "pnpm"), ("bun.lock", "bun"), ("bun.lockb", "bun"), ("yarn.lock", "yarn")]
            let manager = locks.first { exists($0.0) }?.1 ?? "npm"
            return ["dev", "start", "preview", "serve"].compactMap { script in
                guard let command = package.scripts[script],
                      !command.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return nil }
                return ServiceRule(name: script, command: "\(manager) run \(script)")
            }
        }

        func swiftRules() -> [ServiceRule] {
            guard let manifest = read("Package.swift") else { return [] }
            let source = manifest.replacing(/\/\*[\s\S]*?\*\//, with: "").replacing(/\/\/[^\n]*/, with: "")
            let pattern = /\.executableTarget\s*\(\s*name\s*:\s*"([A-Za-z0-9_][A-Za-z0-9_.-]*)"/
            return source.matches(of: pattern).map {
                let target = String($0.1)
                return ServiceRule(name: target, command: "swift run \(target)")
            }
        }

        private func localScripts(_ source: String) -> [ServiceRule] {
            var scripts = false
            var seen = Set<String>()
            var rules: [ServiceRule] = []
            for raw in source.split(whereSeparator: \.isNewline) {
                let line = raw.prefix { $0 != "#" }.trimmingCharacters(in: .whitespaces)
                if line.hasPrefix("[") {
                    scripts = line == "[project.scripts]" || line == "[tool.poetry.scripts]"
                    continue
                }
                guard scripts, let match = line.firstMatch(of: /^["']?([A-Za-z0-9_][A-Za-z0-9_.-]*)["']?\s*=/)
                else { continue }
                let name = String(match.1)
                let path = ".venv/bin/" + name
                if seen.insert(name).inserted, exists(path) {
                    rules.append(ServiceRule(name: name, command: path))
                }
            }
            return rules
        }

        func pythonRules() -> [ServiceRule] {
            let metadata = read("pyproject.toml") ?? ""
            let dependencies = [metadata, read("requirements.txt") ?? ""]
                .joined(separator: "\n").lowercased().replacing(/#[^\n]*/, with: "")
            let local = ".venv/bin/"
            let python = exists(local + "python") ? local + "python" : "python3"
            let file = ["main.py", "app.py", "server.py"].first(where: exists) ?? "main.py"
            let module = String(file.dropLast(3))
            var rules: [ServiceRule] = []
            func tool(_ name: String) -> String {
                exists(local + name) ? local + name : "\(python) -m \(name)"
            }
            func known(_ name: String) -> Bool {
                exists(local + name) || dependencies.contains(name)
            }
            if exists("manage.py") {
                rules.append(ServiceRule(name: "Django", command: "\(python) manage.py runserver {PORT}",
                                         defaultPort: 8000))
            }
            if known("uvicorn") || known("fastapi") {
                let command = known("uvicorn") ? "\(tool("uvicorn")) \(module):app" : "\(tool("fastapi")) dev \(file)"
                rules.append(ServiceRule(name: "ASGI", command: "\(command) --port {PORT}", defaultPort: 8000))
            }
            if known("flask") {
                rules.append(ServiceRule(name: "Flask", command: "\(tool("flask")) run --port {PORT}",
                                         defaultPort: 5000))
            }
            if known("streamlit") {
                let command = "\(tool("streamlit")) run \(file) --server.port {PORT}"
                rules.append(ServiceRule(name: "Streamlit", command: command, defaultPort: 8501))
            }
            rules += localScripts(metadata)
            if rules.isEmpty, exists(local + "python"), exists(file) {
                rules.append(ServiceRule(name: module, command: "\(python) \(file)"))
            }
            return rules
        }
    }
}
