import DevDockCore
import SwiftUI

struct ManifestImportView: View {
    let plan: ProjectImportPlan
    let apply: () -> Void
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(L10n.text("Review Import")).font(.title2)
            if let original = plan.original, original.name != plan.project.name {
                Text(verbatim: "\(original.name) → \(plan.project.name)")
            } else {
                Text(plan.project.name)
            }
            Text(plan.project.rootPath)
                .foregroundStyle(.secondary)
                .textSelection(.enabled)
            if !plan.hasChanges {
                Text(L10n.text("No changes to save."))
            }
            List(plan.changes) { change in
                VStack(alignment: .leading, spacing: 8) {
                    Text(verbatim: "\(L10n.text(change.before == nil ? "Add" : "Update")) · \(change.after.name)")
                        .font(.headline)
                    if let before = change.before { summary(before, title: "Before") }
                    summary(change.after, title: "After")
                }
            }
            Text(L10n.text("Services absent from the file stay in the project. Saving does not start services."))
                .foregroundStyle(.secondary)
            HStack {
                Spacer()
                Button(L10n.text("Cancel")) { dismiss() }.keyboardShortcut(.cancelAction)
                Button(L10n.text("Save Changes"), action: apply).disabled(!plan.hasChanges)
            }
        }
        .padding(22)
        .frame(width: 640, height: 520)
    }

    private func summary(_ rule: ServiceRule, title: String) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(L10n.text(title)).font(.subheadline).bold()
            Text(verbatim: "\(rule.name) · \(L10n.text(rule.kind == .job ? "One-shot job" : "Server or worker"))")
            Text(verbatim: rule.command).font(.body.monospaced()).textSelection(.enabled)
            Text(verbatim: "\(L10n.text("Relative working directory")) · \(rule.relativeWorkingDirectory ?? ".")")
            Text(verbatim: "\(L10n.text("Configured port")) · \(rule.defaultPort.map(String.init) ?? "—")")
            Text(verbatim: "\(L10n.text("Port variable")) · \(rule.injectPort ? rule.portEnvVar : "—")")
            if rule.interactive { Text(L10n.text("Interactive terminal (PTY)")) }
            if let url = rule.browserTemplate { Text("\(L10n.text("Browser URL ({PORT})")) · \(url)") }
            if let path = rule.readinessPath { Text("\(L10n.text("HTTP readiness path")) · \(path)") }
            if let marker = rule.readinessLog { Text("\(L10n.text("Ready when output contains")) · \(marker)") }
            Text(L10n.text(rule.loadEnvironmentFiles ? ".env loading on" : ".env loading off"))
            Text(verbatim: "\(L10n.text("Startup timeout")) · \(rule.startupTimeout) s")
        }
    }
}
