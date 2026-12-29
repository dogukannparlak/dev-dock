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
    @State private var confirmDelete = false
    @Environment(\.dismiss) private var dismiss

    private var isExistingRule: Bool {
        project.services.contains { $0.id == rule.id }
    }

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
                    TextField(L10n.text("Browser URL ({PORT})"), text: optional(\.browserTemplate))
                    TextField(L10n.text("HTTP readiness path"), text: optional(\.readinessPath))
                    TextField(L10n.text("Ready when output contains"), text: optional(\.readinessLog))
                    Toggle(L10n.text("Inject the port as an environment variable"), isOn: $rule.injectPort)
                    if rule.injectPort { TextField(L10n.text("Port variable"), text: $rule.portEnvVar) }
                    if rule.canOverridePort {
                        Toggle(
                            L10n.text("Auto-pick next free port (+1)"),
                            isOn: $rule.autoSelectNextFreePort
                        )
                    }
                }
                Toggle(L10n.text("Interactive terminal (PTY)"), isOn: $rule.interactive)
                Stepper("\(L10n.text("Startup timeout")) · \(rule.startupTimeout) s",
                        value: $rule.startupTimeout, in: 1...600)
                Toggle(L10n.text("Load .env and .env.local"), isOn: $rule.loadEnvironmentFiles)
                Text(L10n.text("Nonsecret environment variables (NAME=value)"))
                TextEditor(text: $variables)
                    .font(.body.monospaced())
                    .frame(height: 80)
                    .accessibilityLabel(L10n.text("Nonsecret environment variables (NAME=value)"))
            }
            .formStyle(.grouped)
            .frame(height: 480)
            if let error { Text(error).foregroundStyle(.red) }
            HStack {
                Button(L10n.text("Preview Environment")) { Task { await previewEnvironment() } }
                if isExistingRule {
                    Button(L10n.text("Delete Service"), role: .destructive) {
                        confirmDelete = true
                    }
                    .disabled(model.snapshot(project: project, rule: rule).state.isActive
                              || model.stackProjectID == project.id)
                }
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
        .confirmationDialog(
            L10n.text("Delete this service rule?"),
            isPresented: $confirmDelete,
            titleVisibility: .visible
        ) {
            Button(L10n.text("Delete Service"), role: .destructive) {
                if model.deleteService(projectID: project.id, serviceID: rule.id) { dismiss() }
            }
            Button(L10n.text("Cancel"), role: .cancel) {}
        } message: {
            Text(rule.name)
        }
    }

    private func optional(_ key: WritableKeyPath<ServiceRule, String?>) -> Binding<String> {
        Binding(get: { rule[keyPath: key] ?? "" }, set: { rule[keyPath: key] = $0.isEmpty ? nil : $0 })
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
            value.browserTemplate = nil
            value.readinessLog = nil
            value.readinessPath = nil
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
