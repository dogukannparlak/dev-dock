import AppKit
import DevDockCore

struct DiscoveryRequest: Identifiable {
    let id = UUID()
    let folder: URL?

    @MainActor static func chooseFolder() -> URL? {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        guard panel.runModal() == .OK else { return nil }
        return panel.url?.standardizedFileURL.resolvingSymlinksInPath()
    }
}

struct DiscoveryDraft: Identifiable {
    var id: String { source.root.path }
    let source: ProjectDiscovery
    var name: String
    var selected: Bool
    var rows: [Row]

    struct Row: Identifiable {
        var id: UUID { rule.id }
        var rule: ServiceRule
        var selected: Bool
        var port: String

        func editedRule() throws -> ServiceRule {
            var value = rule
            let text = port.trimmingCharacters(in: .whitespaces)
            value.defaultPort = Int(text)
            guard text.isEmpty || value.defaultPort != nil else { throw LaunchError.invalidPort }
            return value
        }
    }

    init(_ source: ProjectDiscovery, selected: Bool) {
        self.source = source
        self.name = source.root.lastPathComponent
        self.selected = selected
        self.rows = source.rules.enumerated().map { index, rule in
            Row(rule: rule, selected: index == 0, port: rule.defaultPort.map(String.init) ?? "")
        }
    }

    func project() throws -> ProjectDefinition {
        let rules = try rows.filter(\.selected).map { try $0.editedRule() }
        return try source.reviewed(name: name, rules: rules)
    }
}
