import AppKit
import DevDockCore
import SwiftUI

struct ServiceCard: View {
    let project: ProjectDefinition
    let rule: ServiceRule
    let model: WorkspaceModel
    let edit: () -> Void
    @State private var port = ""
    @State private var showsLog = false

    private var snapshot: ServiceSnapshot { model.snapshot(project: project, rule: rule) }
    private var displayedPort: Int? {
        snapshot.state.isActive ? snapshot.requestedPort : rule.effectivePort
    }

    var body: some View {
        GroupBox {
            VStack(alignment: .leading, spacing: 10) {
                if let displayedPort {
                    let label = L10n.text(snapshot.state.isActive ? "Requested port" : "Configured port")
                    Text(verbatim: "\(label) · \(displayedPort)")
                        .foregroundStyle(.secondary)
                }
                ForEach(Array(Set(snapshot.listeners.map(\.address))).sorted(), id: \.self) { address in
                    Text(address).font(.body.monospaced()).textSelection(.enabled)
                }
                if let error = snapshot.error {
                    Text(L10n.error(error)).foregroundStyle(.red)
                }
                HStack {
                    if snapshot.state.isActive {
                        Button(L10n.text("Stop"), systemImage: "stop.fill") {
                            Task { await model.stop(project: project, rule: rule) }
                        }
                        .disabled(snapshot.state == .stopping || model.isRestarting(project: project, rule: rule))
                        Button(L10n.text("Restart")) {
                            Task { await model.restart(project: project, rule: rule) }
                        }
                        .disabled(snapshot.state == .stopping || model.isRestarting(project: project, rule: rule))
                    } else {
                        Button(L10n.text("Start"), systemImage: "play.fill", action: start)
                            .disabled(!model.canStart(projectID: project.id) || model.conflict != nil
                                      || model.isRestarting(project: project, rule: rule))
                        if rule.canOverridePort {
                            TextField(L10n.text("Port for this run"), text: $port)
                                .frame(width: 128)
                        }
                    }
                    if case .running(_, let activePort) = snapshot.state, let activePort,
                       snapshot.listeners.contains(where: { $0.port == activePort }),
                       let url = URL(string: "http://localhost:\(activePort)") {
                        Link(L10n.text("Open in Browser"), destination: url)
                    }
                    Spacer()
                    Button(L10n.text("Edit"), action: edit).disabled(snapshot.state.isActive)
                }
                DisclosureGroup(L10n.text("Output"), isExpanded: $showsLog) {
                    VStack(alignment: .leading, spacing: 8) {
                        ScrollView {
                            Text(verbatim: snapshot.output.isEmpty ? L10n.text("No output yet.") : snapshot.output)
                                .font(.body.monospaced())
                                .textSelection(.enabled)
                                .frame(maxWidth: .infinity, alignment: .leading)
                        }
                        .frame(height: 150)
                        HStack {
                            Button(L10n.text("Copy Output")) {
                                NSPasteboard.general.clearContents()
                                NSPasteboard.general.setString(snapshot.output, forType: .string)
                            }
                            .disabled(snapshot.output.isEmpty)
                            Button(L10n.text("Clear")) {
                                Task { await model.clearOutput(project: project, rule: rule) }
                            }
                            .disabled(snapshot.output.isEmpty)
                        }
                    }
                    .padding(.top, 6)
                }
            }
            .padding(8)
        } label: {
            HStack {
                Text(rule.name).font(.headline)
                Spacer()
                Text(L10n.status(snapshot.state)).foregroundStyle(.secondary)
            }
        }
    }

    private func start() {
        let input = port.trimmingCharacters(in: .whitespaces)
        let override = Int(input)
        guard input.isEmpty || override.map({ (1...65535).contains($0) }) == true else {
            model.message = L10n.error(LaunchError.invalidPort)
            return
        }
        port = ""
        Task { await model.start(project: project, rule: rule, port: override) }
    }
}
