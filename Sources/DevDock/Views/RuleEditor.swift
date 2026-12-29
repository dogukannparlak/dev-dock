import DevDockCore
import SwiftUI

struct RuleEditor: View {
    let project: ProjectDefinition
    let model: WorkspaceModel
    private let initialVariables: String
    @State private var rule: ServiceRule
    @State private var port: String
    @State private var variables: String
    @State private var error: String?
    @State private var preview: LaunchEnvironment?
    @Environment(\.dismiss) private var dismiss

    init(rule: ServiceRule, project: ProjectDefinition, model: WorkspaceModel) {
        self.project = project
        self.model = model
        _rule = State(initialValue: rule)
        _port = State(initialValue: rule.defaultPort.map(String.init) ?? "")
        let text = rule.environment.sorted { $0.key < $1.key }
            .map { key, value in
                let escaped = value.replacingOccurrences(of: "\\", with: "\\\\")
                    .replacingOccurrences(of: "\"", with: "\\\"")
                return "\(key)=\"\(escaped)\""
            }
            .joined(separator: "\n")
        initialVariables = text
        _variables = State(initialValue: text)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(L10n.text("Service Rule")).font(.title2)
            Form {
                TextField(L10n.text("Name"), text: $rule.name)
                TextField(L10n.text("Shell command"), text: $rule.command)
                    .font(.body.monospaced())
                TextField(L10n.text("Relative working directory"), text: directory)
                Picker(L10n.text("Kind"), selection: $rule.kind) {
                    Text(L10n.text("Server or worker")).tag(ServiceRule.Kind.service)
                    Text(L10n.text("One-shot job")).tag(ServiceRule.Kind.job)
                }
                if rule.kind == .service {
                    TextField(L10n.text("Default TCP port"), text: $port)
                    Toggle(L10n.text("Inject the port as an environment variable"), isOn: $rule.injectPort)
                    if rule.injectPort { TextField(L10n.text("Port variable"), text: $rule.portEnvVar) }
                }
                Stepper("\(L10n.text("Startup timeout")) · \(rule.startupTimeout) s",
                        value: $rule.startupTimeout, in: 1...600)
                Toggle(L10n.text("Load .env and .env.local"), isOn: $rule.loadEnvironmentFiles)
                Text(L10n.text("Nonsecret environment variables (NAME=value)"))
                TextEditor(text: $variables)
                    .font(.body.monospaced())
                    .frame(height: 80)
                    .accessibilityLabel(L10n.text("Nonsecret environment variables (NAME=value)"))
            }
            if let error { Text(error).foregroundStyle(.red) }
            HStack {
                Button(L10n.text("Preview Environment")) { Task { await previewEnvironment() } }
                Spacer()
                Button(L10n.text("Cancel")) { dismiss() }.keyboardShortcut(.cancelAction)
                Button(L10n.text("Save")) { Task { await save() } }.keyboardShortcut(.defaultAction)
            }
        }
        .padding(24)
        .frame(width: 560)
        .sheet(isPresented: Binding(get: { preview != nil }, set: { if !$0 { preview = nil } })) {
            if let preview { EnvironmentPreview(entries: preview.entries) }
        }
    }

    private var directory: Binding<String> {
        Binding(get: { rule.relativeWorkingDirectory ?? "" },
                set: { rule.relativeWorkingDirectory = $0.isEmpty ? nil : $0 })
    }

    private func draft() throws -> ServiceRule {
        var value = rule
        value.name = value.name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !value.name.isEmpty else { throw RuleEditorError.missingName }
        if value.kind == .job {
            value.defaultPort = nil
            value.portOverride = nil
        } else {
            let input = port.trimmingCharacters(in: .whitespaces)
            let parsed = Int(input)
            guard input.isEmpty || parsed.map({ (1...65535).contains($0) }) == true else {
                throw LaunchError.invalidPort
            }
            value.defaultPort = parsed
        }
        if variables != initialVariables { value.environment = try DotEnv.parse(variables) }
        return value
    }

    private func validated() async -> (ServiceRule, LaunchEnvironment)? {
        do {
            let value = try draft()
            let environment = try await model.supervisor.preview(project: project, rule: value)
            error = nil
            return (value, environment)
        } catch RuleEditorError.missingName {
            error = L10n.text("Enter a service name.")
        } catch let invalid as DotEnv.InvalidLine {
            error = "\(L10n.text("Invalid environment assignment on line")) \(invalid.line)"
        } catch {
            self.error = L10n.error(error)
        }
        return nil
    }

    private func save() async {
        guard let (value, _) = await validated() else { return }
        if model.saveRule(value, projectID: project.id) { dismiss() }
    }

    private func previewEnvironment() async {
        preview = await validated()?.1
    }
}

private enum RuleEditorError: Error {
    case missingName
}
