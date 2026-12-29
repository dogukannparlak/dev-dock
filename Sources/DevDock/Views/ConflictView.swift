import DevDockCore
import SwiftUI

struct ConflictView: View {
    let model: WorkspaceModel
    @State private var port = ""
    @State private var confirmStop = false
    @State private var confirmDependencies = false
    @State private var proposedPort: Int?
    @State private var error: String?
    @State private var fetchingPort = false

    var body: some View {
        if let current = model.conflict {
            VStack(alignment: .leading, spacing: 14) {
                Text(verbatim: "\(L10n.text("TCP port in use")) · \(current.occupied.port)")
                    .font(.title2)
                Text(current.request.rule.name).foregroundStyle(.secondary)
                ForEach(Array(current.occupied.listeners.enumerated()), id: \.offset) { _, listener in
                    VStack(alignment: .leading) {
                        Text(verbatim: "\(listener.command) · PID \(listener.pid) · \(listener.address)")
                        if let path = listener.executablePath {
                            Text(path).font(.caption).foregroundStyle(.secondary).textSelection(.enabled)
                        }
                    }
                }
                if current.occupied.listeners.isEmpty {
                    Text(L10n.text("The port is reserved or the holder cannot be identified."))
                        .foregroundStyle(.secondary)
                }
                if let error { Text(error).foregroundStyle(.red) }
                if current.occupied.canChangePort {
                    alternativePort(current)
                } else {
                    Text(L10n.text("This service uses a fixed port, so automatic +1 cannot be applied."))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                HStack {
                    Button(L10n.text("Cancel")) { model.conflict = nil }
                        .keyboardShortcut(.cancelAction)
                    Spacer()
                    if current.occupied.canStopHolder {
                        Button(L10n.text(current.force ? "Force Stop and Retry" : "Stop Holder and Retry"),
                               role: .destructive) { confirmStop = true }
                    }
                }
                .disabled(model.isResolvingPort)
            }
            .padding(24)
            .frame(width: 530)
            .confirmationDialog(
                L10n.text(current.force ? "Force stop this process?" : "Stop this process?"),
                isPresented: $confirmStop, titleVisibility: .visible
            ) {
                Button(L10n.text(current.force ? "Force Stop" : "Stop"), role: .destructive) {
                    Task { await model.stopHolder(current) }
                }
            }
            .confirmationDialog(
                L10n.text("Confirm downstream configuration"), isPresented: $confirmDependencies,
                titleVisibility: .visible
            ) {
                Button(L10n.text("Use Port and Continue")) {
                    if let proposedPort { model.resolve(current, port: proposedPort) }
                }
            } message: {
                Text(L10n.text("The following services keep their configured URLs and environment values."))
            }
        }
    }

    private func alternativePort(_ current: LaunchRequest.Conflict) -> some View {
        HStack {
            TextField(L10n.text("Port for this run"), text: $port)
                .frame(width: 135)
            Button(L10n.text("Use Port")) {
                guard let value = Int(port), (1...65535).contains(value) else {
                    error = L10n.error(LaunchError.invalidPort)
                    return
                }
                use(value, current: current)
            }
            Button(L10n.text("Use Next Free Port")) {
                fetchingPort = true
                Task {
                    defer { fetchingPort = false }
                    do {
                        let value = try await model.supervisor.nextFreePort(after: current.occupied.port)
                        guard model.conflict?.id == current.id else { return }
                        use(value, current: current)
                    } catch {
                        self.error = L10n.error(error)
                    }
                }
            }
        }
        .disabled(fetchingPort || model.isResolvingPort)
    }

    private func use(_ value: Int, current: LaunchRequest.Conflict) {
        error = nil
        if current.request.rules.count > 1 {
            proposedPort = value
            confirmDependencies = true
        } else {
            model.resolve(current, port: value)
        }
    }
}
