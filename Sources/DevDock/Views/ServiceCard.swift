import AppKit
import DevDockCore
import SwiftUI

struct ServiceCard: View {
    let project: ProjectDefinition
    let rule: ServiceRule
    let model: WorkspaceModel
    var serviceIndex = 0
    var serviceCount = 1
    let edit: () -> Void
    @State private var port = ""
    @State private var showsLog = false
    @State private var confirmDelete = false
    @State private var showSharedPorts = false
    @State private var assigningPort = false

    private var snapshot: ServiceSnapshot { model.snapshot(project: project, rule: rule) }
    private var displayedPort: Int? {
        snapshot.state.isActive ? snapshot.requestedPort : rule.effectivePort
    }

    var body: some View {
        GroupBox {
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 6) {
                    if let dir = rule.relativeWorkingDirectory?.trimmingCharacters(in: .whitespacesAndNewlines),
                       !dir.isEmpty {
                        Text(dir)
                            .font(.caption.monospaced())
                            .foregroundStyle(.secondary)
                            .padding(.horizontal, 5)
                            .padding(.vertical, 1)
                            .background(.quaternary, in: RoundedRectangle(cornerRadius: 4))
                    }
                    Text(rule.resolvedCommand())
                        .font(.caption.monospaced())
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                        .truncationMode(.middle)
                        .textSelection(.enabled)
                }
                if displayedPort == nil { Text(L10n.text("No port configured")).foregroundStyle(.secondary) }
                if let displayedPort {
                    let label = L10n.text(snapshot.state.isActive ? "Requested port" : "Configured port")
                    let sharedWith = model.projectsSharingPort(displayedPort, excluding: project.id)
                    HStack(spacing: 8) {
                        if snapshot.state.isActive,
                           let configured = rule.effectivePort,
                           configured != displayedPort {
                            Text(verbatim: "\(label) · \(displayedPort) (\(L10n.text("Default")) :\(configured))")
                                .foregroundStyle(.secondary)
                        } else {
                            Text(verbatim: "\(label) · \(displayedPort)")
                                .foregroundStyle(.secondary)
                        }
                        if !sharedWith.isEmpty {
                            Button {
                                showSharedPorts.toggle()
                            } label: {
                                Text(verbatim: "\(L10n.text("Shared port")) (\(sharedWith.count))")
                                    .font(.caption2)
                                    .foregroundStyle(.orange)
                                    .padding(.horizontal, 6)
                                    .padding(.vertical, 2)
                                    .background(.orange.opacity(0.14), in: Capsule())
                            }
                            .buttonStyle(.plain)
                            .help(sharedWith.joined(separator: ", "))
                            .popover(isPresented: $showSharedPorts) {
                                VStack(alignment: .leading, spacing: 10) {
                                    Text(verbatim: ":\(displayedPort) · \(L10n.text("Shared with"))")
                                        .font(.headline)
                                    ForEach(sharedWith, id: \.self) { name in
                                        Label(name, systemImage: "folder").font(.callout)
                                    }
                                    if !snapshot.state.isActive {
                                        Divider()
                                        Button(L10n.text(assigningPort ? "Searching..." : "Assign Free Port")) {
                                            assigningPort = true
                                            Task {
                                                _ = await model.assignNextFreePort(
                                                    projectID: project.id, serviceID: rule.id
                                                )
                                                assigningPort = false
                                                showSharedPorts = false
                                            }
                                        }
                                        .disabled(assigningPort)
                                    }
                                }
                                .padding(14)
                                .frame(minWidth: 220)
                            }
                        }
                    }
                }
                ForEach(Array(Set(snapshot.listeners.map(\.address))).sorted(), id: \.self) { address in
                    Text(address).font(.body.monospaced()).textSelection(.enabled)
                }
                ServiceDiagnostics(snapshot: snapshot, inventory: model.ports.inventory)
                if let diagnostic = OutputDiagnostic.detect(in: snapshot.output) {
                    HStack(spacing: 8) {
                        Label(diagnosticText(diagnostic), systemImage: "exclamationmark.triangle.fill")
                            .font(.callout)
                            .foregroundStyle(.orange)
                        if diagnostic == .dockerDaemonUnavailable, let containerApp = installedContainerApp() {
                            Button(L10n.text("Open") + " \(containerApp.name)") {
                                NSWorkspace.shared.open(containerApp.url)
                            }
                            .controlSize(.small)
                        }
                    }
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
                    if let url = rule.browserURL(for: snapshot) {
                        Link(L10n.text("Open in Browser"), destination: url)
                        CopyButton(title: L10n.text("Copy URL"), value: url.absoluteString)
                    }
                    Spacer()
                    if serviceCount > 1 {
                        Button(L10n.text("Move Up"), systemImage: "arrow.up") {
                            model.moveService(projectID: project.id, serviceID: rule.id, offset: -1)
                        }
                        .labelStyle(.iconOnly)
                        .disabled(serviceIndex <= 0 || model.stackProjectID == project.id)
                        .help(L10n.text("Move Up"))
                        Button(L10n.text("Move Down"), systemImage: "arrow.down") {
                            model.moveService(projectID: project.id, serviceID: rule.id, offset: 1)
                        }
                        .labelStyle(.iconOnly)
                        .disabled(serviceIndex >= serviceCount - 1 || model.stackProjectID == project.id)
                        .help(L10n.text("Move Down"))
                    }
                    Button(L10n.text("Run in Terminal"), systemImage: "terminal") {
                        let base = URL(fileURLWithPath: project.rootPath, isDirectory: true)
                        let dir = rule.relativeWorkingDirectory
                            .map { base.appendingPathComponent($0, isDirectory: true).path } ?? project.rootPath
                        ProjectActions.openInTerminal(directory: dir, command: rule.resolvedCommand())
                    }
                    .labelStyle(.iconOnly)
                    .help(L10n.text("Run in Terminal"))
                    Button(L10n.text("Edit"), action: edit).disabled(snapshot.state.isActive)
                    Button(L10n.text("Delete Service"), systemImage: "trash", role: .destructive) {
                        confirmDelete = true
                    }
                    .labelStyle(.iconOnly)
                    .disabled(snapshot.state.isActive || model.stackProjectID == project.id)
                    .help(L10n.text("Delete Service"))
                }
                VStack(alignment: .leading, spacing: 6) {
                    HStack(spacing: 6) {
                        Button {
                            withAnimation(.easeInOut(duration: 0.16)) { showsLog.toggle() }
                        } label: {
                            HStack(spacing: 6) {
                                Image(systemName: showsLog ? "chevron.down" : "chevron.right")
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(.secondary)
                                    .frame(width: 12)
                                Text(L10n.text("Output"))
                                    .foregroundStyle(.primary)
                                Spacer(minLength: 0)
                            }
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(L10n.text("Output"))
                        PinConsoleButton(model: model, key: model.key(project: project, rule: rule))
                    }
                    if showsLog {
                        ConsoleView(project: project, rule: rule, model: model)
                    }
                }
            }
            .padding(8)
        } label: {
            HStack(spacing: 6) {
                Text(rule.name).font(.headline)
                if snapshot.detectedScheme == .https {
                    Text(verbatim: "HTTPS")
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(.green)
                        .padding(.horizontal, 5)
                        .padding(.vertical, 1)
                        .background(.green.opacity(0.14), in: Capsule())
                }
                if case .degraded(let code) = snapshot.health {
                    Text(verbatim: "\(L10n.text("Degraded")) (\(code))")
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(.orange)
                        .padding(.horizontal, 5)
                        .padding(.vertical, 1)
                        .background(.orange.opacity(0.15), in: Capsule())
                }
                Spacer()
                Text(L10n.status(snapshot.state)).foregroundStyle(.secondary)
            }
        }
        .confirmationDialog(
            L10n.text("Delete this service rule?"),
            isPresented: $confirmDelete,
            titleVisibility: .visible
        ) {
            Button(L10n.text("Delete Service"), role: .destructive) {
                model.deleteService(projectID: project.id, serviceID: rule.id)
            }
            Button(L10n.text("Cancel"), role: .cancel) {}
        } message: {
            Text(rule.name)
        }
    }

    private func diagnosticText(_ diagnostic: OutputDiagnostic) -> String {
        switch diagnostic {
        case .dockerDaemonUnavailable:
            if installedContainerApp() == nil {
                return L10n.text("OrbStack or Docker Desktop is not installed.")
            }
            return L10n.text("Docker / OrbStack is not running. Start it first.")
        case .connectionRefused(let endpoint):
            if let endpoint {
                return "\(L10n.text("Dependent service refused connection")) (\(endpoint))."
            }
            return L10n.text("Dependent service refused connection.")
        case .addressInUse:
            return L10n.text("Port is already in use by another process.")
        case .missingDependency:
            return L10n.text("Missing dependency or virtual environment.")
        case .missingDatabaseExtension(let ext):
            return "\(L10n.text("Missing PostgreSQL extension")) (\(ext))."
        }
    }

    private func installedContainerApp() -> (name: String, url: URL)? {
        let candidates = [
            ("OrbStack", "/Applications/OrbStack.app"),
            ("Docker", "/Applications/Docker.app")
        ]
        for (name, path) in candidates where FileManager.default.fileExists(atPath: path) {
            return (name, URL(fileURLWithPath: path))
        }
        return nil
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
