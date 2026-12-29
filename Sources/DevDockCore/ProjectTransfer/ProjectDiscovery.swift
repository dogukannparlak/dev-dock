import Foundation

/// Adaylar yalnızca dosya verisinden üretilir. Paket yöneticisi veya kabuk çağrılmaz.
public struct ProjectDiscovery: Sendable {
    public let root: URL
    public let rules: [ServiceRule]
    public let composePorts: [Int]
    public let stacks: [String]
    public let scriptPreviews: [UUID: String]
    public let manifestName: String?
    public let usedManifest: Bool

    public static let composeNames = ["compose.yaml", "compose.yml", "docker-compose.yaml", "docker-compose.yml"]
    public static let composeSubfolders = ["infrastructure", "docker", "deploy", "ops"]
    public static let subprojectFolders = ["frontend", "web", "client", "backend", "api", "server", "app"]
    static let markers = ["devdock.json", "Makefile"] + composeNames + [
        ".git", "package.json", "Package.swift", "pyproject.toml", "requirements.txt", "manage.py", ".venv"
    ]

    public init(root: URL) {
        let canonical = root.standardizedFileURL.resolvingSymlinksInPath()
        let folder = Folder(root: canonical, relativeDirectory: nil)
        self.root = canonical
        if let manifest = folder.manifestProject() {
            self.rules = manifest.services
            self.composePorts = []
            self.stacks = ["Manifest"]
            self.scriptPreviews = [:]
            self.manifestName = manifest.name
            self.usedManifest = true
            return
        }
        var suggestions: [ServiceRule] = []
        var previews: [UUID: String] = [:]
        var detectedStacks: [String] = []
        Self.collect(from: folder, into: &suggestions, previews: &previews, stacks: &detectedStacks)
        if let compose = Self.composeNames.lazy.compactMap(folder.read).first {
            composePorts = ComposePorts.parse(compose)
            suggestions.append(ServiceRule(name: "Compose", command: "docker compose up",
                                           defaultPort: composePorts.first, injectPort: false))
            Self.appendUnique("Docker", to: &detectedStacks)
        } else if let nested = folder.nestedComposeRule() {
            composePorts = nested.ports
            suggestions.append(nested.rule)
            Self.appendUnique("Docker", to: &detectedStacks)
        } else {
            composePorts = []
        }
        let makeRules = folder.makefileRules()
        if !makeRules.isEmpty {
            suggestions += makeRules
            Self.appendUnique("Make", to: &detectedStacks)
        }
        for subName in Self.subprojectFolders {
            guard let subRoot = folder.subfolder(named: subName) else { continue }
            let subFolder = Folder(root: subRoot, relativeDirectory: subName)
            Self.collect(from: subFolder, into: &suggestions, previews: &previews, stacks: &detectedStacks)
        }
        self.rules = suggestions
        self.stacks = detectedStacks
        self.scriptPreviews = previews
        self.manifestName = nil
        self.usedManifest = false
    }

    public func reviewed(name: String, rules: [ServiceRule]) throws -> ProjectDefinition {
        let manifest = ProjectManifest(schemaVersion: 1, name: name, services: rules.map(ManifestService.init))
        return try ProjectImportPlan(manifest: manifest, root: root, existing: nil).project
    }

    static func hasProjectMarker(at directory: URL) -> Bool {
        let manager = FileManager.default
        if markers.contains(where: { manager.fileExists(atPath: directory.appendingPathComponent($0).path) }) {
            return true
        }
        let subMarkers = ["package.json", "Package.swift", "pyproject.toml", "requirements.txt", "manage.py"]
        for subName in subprojectFolders {
            let sub = directory.appendingPathComponent(subName, isDirectory: true)
            guard let info = try? sub.resourceValues(forKeys: [.isDirectoryKey, .isSymbolicLinkKey]),
                  info.isDirectory == true, info.isSymbolicLink == false else { continue }
            if subMarkers.contains(where: { manager.fileExists(atPath: sub.appendingPathComponent($0).path) }) {
                return true
            }
        }
        return false
    }

    private static func collect(
        from folder: Folder, into suggestions: inout [ServiceRule],
        previews: inout [UUID: String], stacks: inout [String]
    ) {
        let node = folder.nodeRules()
        if !node.isEmpty {
            appendUnique("Node", to: &stacks)
            for item in node {
                suggestions.append(item.rule)
                previews[item.rule.id] = item.script
            }
        }
        let python = folder.pythonRules()
        if !python.isEmpty {
            appendUnique("Python", to: &stacks)
            suggestions += python
        }
        let swift = folder.swiftRules()
        if !swift.isEmpty {
            appendUnique("Swift", to: &stacks)
            suggestions += swift
        }
    }

    private static func appendUnique(_ label: String, to list: inout [String]) {
        if !list.contains(label) { list.append(label) }
    }

    private struct Package: Decodable { let scripts: [String: String] }
    fileprivate struct NodeSuggestion { let rule: ServiceRule; let script: String }

    fileprivate struct Folder {
        let root: URL
        let relativeDirectory: String?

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

        func manifestProject() -> ProjectDefinition? {
            guard let text = read("devdock.json"),
                  let manifest = try? ProjectManifest.decode(Data(text.utf8)),
                  let plan = try? ProjectImportPlan(manifest: manifest, root: root, existing: nil) else {
                return nil
            }
            return plan.project
        }

        func label(_ base: String) -> String {
            relativeDirectory.map { "\($0): \(base)" } ?? base
        }

        func nodeRules() -> [NodeSuggestion] {
            guard let text = read("package.json"),
                  let package = try? JSONDecoder().decode(Package.self, from: Data(text.utf8)) else { return [] }
            let locks = [("pnpm-lock.yaml", "pnpm"), ("bun.lock", "bun"), ("bun.lockb", "bun"), ("yarn.lock", "yarn")]
            let manager = locks.first { exists($0.0) }?.1 ?? "npm"
            return ["dev", "start", "preview", "serve"].compactMap { script in
                guard let command = package.scripts[script]?.trimmingCharacters(in: .whitespacesAndNewlines),
                      !command.isEmpty else { return nil }
                let rule = ServiceRule(
                    name: label(script),
                    command: "\(manager) run \(script)",
                    relativeWorkingDirectory: relativeDirectory,
                    defaultPort: Self.inferredNodePort(from: command)
                )
                return NodeSuggestion(rule: rule, script: command)
            }
        }

        private static func inferredNodePort(from script: String) -> Int? {
            let explicit = [
                /(?:--port|-p)\s*[=\s]\s*([0-9]{1,5})\b/,
                /\bPORT=([0-9]{1,5})\b/
            ]
            for pattern in explicit {
                if let match = script.firstMatch(of: pattern),
                   let port = Int(match.1), (1...65535).contains(port) {
                    return port
                }
            }
            let lower = script.lowercased()
            let defaults: [(String, Int)] = [
                ("vite", 5173), ("svelte-kit", 5173), ("astro", 4321), ("ng serve", 4200),
                ("next ", 3000), ("next\t", 3000), ("nuxt", 3000), ("react-scripts", 3000),
                ("remix", 3000), ("gatsby", 8000), ("vue-cli-service", 8080), ("webpack", 8080)
            ]
            if lower == "next" || lower == "vite" || lower == "astro" {
                return lower == "vite" ? 5173 : (lower == "astro" ? 4321 : 3000)
            }
            return defaults.first { lower.contains($0.0) }?.1
        }

        func swiftRules() -> [ServiceRule] {
            guard let manifest = read("Package.swift") else { return [] }
            let source = manifest.replacing(/\/\*[\s\S]*?\*\//, with: "").replacing(/\/\/[^\n]*/, with: "")
            let pattern = /\.executableTarget\s*\(\s*name\s*:\s*"([A-Za-z0-9_][A-Za-z0-9_.-]*)"/
            return source.matches(of: pattern).map {
                let target = String($0.1)
                return ServiceRule(
                    name: label(target), command: "swift run \(target)",
                    relativeWorkingDirectory: relativeDirectory
                )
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
                    rules.append(ServiceRule(name: label(name), command: path,
                                             relativeWorkingDirectory: relativeDirectory))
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
                rules.append(ServiceRule(name: label("Django"), command: "\(python) manage.py runserver {PORT}",
                                         relativeWorkingDirectory: relativeDirectory, defaultPort: 8000))
            }
            if known("uvicorn") || known("fastapi") {
                let command = known("uvicorn") ? "\(tool("uvicorn")) \(module):app" : "\(tool("fastapi")) dev \(file)"
                rules.append(ServiceRule(name: label("ASGI"), command: "\(command) --port {PORT}",
                                         relativeWorkingDirectory: relativeDirectory, defaultPort: 8000))
            }
            if known("flask") {
                rules.append(ServiceRule(name: label("Flask"), command: "\(tool("flask")) run --port {PORT}",
                                         relativeWorkingDirectory: relativeDirectory, defaultPort: 5000))
            }
            if known("streamlit") {
                let command = "\(tool("streamlit")) run \(file) --server.port {PORT}"
                rules.append(ServiceRule(name: label("Streamlit"), command: command,
                                         relativeWorkingDirectory: relativeDirectory, defaultPort: 8501))
            }
            rules += localScripts(metadata)
            if rules.isEmpty, exists(local + "python"), exists(file) {
                rules.append(ServiceRule(name: label(module), command: "\(python) \(file)",
                                         relativeWorkingDirectory: relativeDirectory))
            }
            return rules
        }
    }
}

private struct MakeTargetTemplate {
    let target: String
    let label: String
    let kind: ServiceRule.Kind
}

private extension ProjectDiscovery.Folder {
    func exists(_ name: String) -> Bool {
        FileManager.default.fileExists(atPath: root.appendingPathComponent(name).path)
    }

    func subfolder(named name: String) -> URL? {
        let url = root.appendingPathComponent(name, isDirectory: true)
        guard let info = try? url.resourceValues(forKeys: [.isDirectoryKey, .isSymbolicLinkKey]),
              info.isDirectory == true, info.isSymbolicLink == false else { return nil }
        return url.standardizedFileURL.resolvingSymlinksInPath()
    }

    func nestedComposeRule() -> (rule: ServiceRule, ports: [Int])? {
        for dirName in ProjectDiscovery.composeSubfolders {
            guard let sub = subfolder(named: dirName) else { continue }
            let subFolder = ProjectDiscovery.Folder(root: sub, relativeDirectory: dirName)
            for file in ProjectDiscovery.composeNames {
                if let content = subFolder.read(file) {
                    let rel = "\(dirName)/\(file)"
                    let ports = ComposePorts.parse(content)
                    let rule = ServiceRule(
                        name: "Infrastructure (\(dirName))",
                        command: "docker compose -f \(rel) up -d",
                        kind: .job,
                        injectPort: false,
                        startupTimeout: 60
                    )
                    return (rule, ports)
                }
            }
        }
        return nil
    }

    func makefileRules() -> [ServiceRule] {
        guard let text = read("Makefile") else { return [] }
        let preferred: [MakeTargetTemplate] = [
            .init(target: "infra-up", label: "Infrastructure", kind: .job),
            .init(target: "server", label: "Server", kind: .service),
            .init(target: "dev", label: "Dev", kind: .service),
            .init(target: "run", label: "Run", kind: .service),
            .init(target: "start", label: "Start", kind: .service),
            .init(target: "api", label: "API", kind: .service),
            .init(target: "web", label: "Web", kind: .service),
            .init(target: "demo", label: "Demo", kind: .service)
        ]
        var defined = Set<String>()
        for raw in text.split(whereSeparator: \.isNewline) {
            if let match = raw.firstMatch(of: /^([A-Za-z0-9_-]+)\s*:(?!=)/) {
                defined.insert(String(match.1))
            }
        }
        return preferred.compactMap { item in
            guard defined.contains(item.target) else { return nil }
            return ServiceRule(
                name: label(item.label),
                command: "make \(item.target)",
                relativeWorkingDirectory: relativeDirectory,
                kind: item.kind,
                injectPort: item.kind == .service
            )
        }
    }
}
