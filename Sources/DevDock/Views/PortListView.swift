import DevDockCore
import SwiftUI

struct PortListView: View {
    let model: WorkspaceModel
    @State private var input = ""
    @State private var query = ""
    @State private var probedWebURLs: [Int: URL?] = [:]
    @Environment(\.dismiss) private var dismiss

    private var port: Int? {
        guard let value = Int(input), (1...65535).contains(value) else { return nil }
        return value
    }

    private var searchTerms: [String] {
        query.split(separator: " ").map(String.init)
    }

    private func managedBrowserURL(for listener: PortListener) -> URL? {
        for project in model.projects {
            for rule in project.services {
                let snapshot = model.snapshot(project: project, rule: rule)
                if snapshot.listeners.contains(where: { $0.pid == listener.pid && $0.port == listener.port }),
                   let url = rule.browserURL(for: snapshot) {
                    return url
                }
            }
        }
        return nil
    }

    private func matches(listener: PortListener, inventory: ListenerInventory) -> Bool {
        guard !searchTerms.isEmpty else { return true }
        let reading = inventory.processes[listener.pid]
        let fields = [
            String(listener.port),
            listener.address,
            listener.command,
            reading?.project,
            reading?.framework,
            reading?.origin,
            reading?.directory
        ].compactMap { $0 }
        return searchTerms.allSatisfy { term in
            fields.contains { $0.localizedStandardContains(term) }
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text(L10n.text("Ports")).font(.title2)
                Spacer()
                TextField(L10n.text("Search ports"), text: $query)
                    .textFieldStyle(.roundedBorder)
                    .frame(width: 200)
                TextField(L10n.text("TCP port"), text: $input).frame(width: 90)
                Button(L10n.text("Pin port")) {
                    if let port { model.ports.toggle(port) }
                    input = ""
                }.disabled(port == nil || model.ports.pinned.contains(port ?? 0))
                Button(L10n.text("OK")) { dismiss() }.keyboardShortcut(.cancelAction)
            }
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    PinnedPortsView(model: model, searchTerms: searchTerms)
                    if let inventory = model.ports.inventory {
                        ForEach([false, true], id: \.self) { managed in
                            let rows = inventory.listeners.filter {
                                inventory.managed.contains($0.pid) == managed
                                && matches(listener: $0, inventory: inventory)
                            }
                            Text(L10n.text(managed ? "Managed" : "External")).font(.headline)
                            if rows.isEmpty {
                                Text(searchTerms.isEmpty ? "—" : L10n.text("No matching ports"))
                                    .foregroundStyle(.secondary)
                            }
                            ForEach(rows, id: \.stableKey) { listener in
                                VStack(alignment: .leading) {
                                    HStack {
                                        PinButton(watch: model.ports, port: listener.port)
                                        Text(verbatim: "\(listener.address) · \(listener.command)")
                                            .font(.body.monospaced())
                                        Spacer()
                                        if let url = resolvedWebURL(for: listener, inventory: inventory) {
                                            Link(destination: url) {
                                                Label(L10n.text("Open in Browser"), systemImage: "globe")
                                                    .labelStyle(.iconOnly)
                                            }
                                            .help("\(L10n.text("Open in Browser")): \(url.absoluteString)")
                                        }
                                        if let appURL = listener.appBundleURL() {
                                            Button(L10n.text("Open App"), systemImage: "macwindow") {
                                                NSWorkspace.shared.open(appURL)
                                            }
                                            .labelStyle(.iconOnly)
                                            .help("\(L10n.text("Open App")): \(appURL.lastPathComponent)")
                                        }
                                        FreePortButton(model: model, port: listener.port)
                                    }
                                    ProcessLine(pid: listener.pid, reading: inventory.processes[listener.pid])
                                }
                                Divider()
                            }
                        }
                    }
                }.textSelection(.enabled)
            }
        }
        .padding(18)
        .frame(minWidth: 640, idealWidth: 760, minHeight: 440, idealHeight: 560)
        .task(id: model.ports.inventory?.listeners.map(\.port)) {
            await probeOpenPorts()
        }
    }

    private func resolvedWebURL(for listener: PortListener, inventory: ListenerInventory) -> URL? {
        if let managed = managedBrowserURL(for: listener) { return managed }
        if WebInterfaceHeuristic.isNonWebService(port: listener.port, command: listener.command) { return nil }
        if let entry = probedWebURLs[listener.port] { return entry }
        return nil
    }

    private func probeOpenPorts() async {
        guard let listeners = model.ports.inventory?.listeners else { return }
        let candidates = Set(listeners.filter {
            !WebInterfaceHeuristic.isNonWebService(port: $0.port, command: $0.command)
        }.map(\.port))
        let unprobed = candidates.filter { probedWebURLs[$0] == nil }
        guard !unprobed.isEmpty else { return }
        await withTaskGroup(of: (Int, URL?).self) { group in
            for port in unprobed {
                group.addTask {
                    (port, await LoopbackEndpointProbe.probeWebUI(port: port))
                }
            }
            for await (port, url) in group {
                if !Task.isCancelled {
                    probedWebURLs[port] = url
                }
            }
        }
    }
}

private extension PortListener {
    var stableKey: String { "\(pid)-\(address)" }
}

struct PinnedPortsView: View {
    let model: WorkspaceModel
    var searchTerms: [String] = []

    private var visiblePorts: [Int] {
        guard !searchTerms.isEmpty else { return model.ports.pinned }
        return model.ports.pinned.filter { port in
            let conflict = model.ports.inventory?.conflicts[port]
            let fields = [String(port)] + (conflict?.listeners.flatMap { [$0.address, $0.command] } ?? [])
            return searchTerms.allSatisfy { term in
                fields.contains { $0.localizedStandardContains(term) }
            }
        }
    }

    var body: some View {
        VStack(alignment: .leading) {
            Text(L10n.text("Pinned ports")).font(.headline)
            if model.ports.failed {
                Text(L10n.error(LaunchError.portInspectionFailed)).foregroundStyle(.red)
            }
            ForEach(visiblePorts, id: \.self) { port in
                HStack {
                    PinButton(watch: model.ports, port: port)
                    Text(verbatim: ":\(port)").monospacedDigit()
                    Text(status(port)).foregroundStyle(.secondary)
                    Spacer()
                    if let url = pinnedWebURL(for: port) {
                        Link(destination: url) {
                            Label(L10n.text("Open in Browser"), systemImage: "globe")
                                .labelStyle(.iconOnly)
                        }
                        .help(L10n.text("Open in Browser"))
                    }
                    FreePortButton(model: model, port: port)
                }
            }
        }
        .onAppear { model.ports.present(true) }
        .onDisappear { model.ports.present(false) }
    }

    private func status(_ port: Int) -> String {
        guard let inventory = model.ports.inventory, !inventory.unknownPorts.contains(port) else {
            return L10n.text("Unknown")
        }
        return L10n.text(inventory.conflicts[port] == nil ? "Closed" : "Open")
    }

    private func pinnedWebURL(for port: Int) -> URL? {
        guard let inventory = model.ports.inventory,
              let listener = inventory.conflicts[port]?.listeners.first else { return nil }
        return listener.probableWebURL(reading: inventory.processes[listener.pid])
    }
}

private struct PinButton: View {
    let watch: PortWatch
    let port: Int

    var body: some View {
        let pinned = watch.pinned.contains(port)
        Button(L10n.text(pinned ? "Unpin port" : "Pin port"), systemImage: pinned ? "pin.fill" : "pin") {
            watch.toggle(port)
        }
        .labelStyle(.iconOnly)
    }
}

private struct FreePortButton: View {
    let model: WorkspaceModel
    let port: Int
    @State private var pending: PortConflict?
    @State private var force = false
    @State private var working = false
    @State private var failure: String?

    var body: some View {
        let conflict = model.ports.inventory?.conflicts[port]
        Button(L10n.text("Free port")) {
            pending = conflict
            force = false
        }
        .disabled(working || conflict?.canStopHolder != true || model.isQuitting)
        .alert(L10n.text(force ? "Force stop this process?" : "Stop this process?"),
               isPresented: Binding(get: { pending != nil }, set: { if !$0 { pending = nil } }),
               presenting: pending) { holder in
            Button(L10n.text("Cancel"), role: .cancel) {}
            Button(L10n.text(force ? "Force Stop" : "Stop"), role: .destructive) {
                Task { await free(holder) }
            }
        } message: { holder in
            if let listener = holder.listeners.first {
                Text(verbatim: "\(listener.command) · PID \(listener.pid) · \(listener.address)")
            }
        }
        .alert(failure ?? "", isPresented: Binding(get: { failure != nil }, set: { if !$0 { failure = nil } })) {
            Button(L10n.text("OK")) {}
        }
    }

    private func free(_ holder: PortConflict) async {
        working = true
        defer {
            model.ports.invalidate()
            working = false
        }
        do {
            if try await !model.supervisor.freePort(holder, force: force) {
                force = true
                pending = holder
            }
        } catch {
            failure = L10n.error(error)
        }
    }
}

struct ServiceDiagnostics: View {
    let snapshot: ServiceSnapshot
    let inventory: ListenerInventory?

    var body: some View {
        if let signal = snapshot.exitSignal {
            Text(verbatim: "\(L10n.text("Exit signal")) · \(signal)")
        }
        if let pid = snapshot.leaderPID {
            let target = snapshot.listeners.first { $0.port == snapshot.requestedPort }?.pid ?? pid
            ProcessLine(pid: target, reading: inventory?.processes[target])
        }
        ForEach(snapshot.unverifiedPorts, id: \.self) { port in
            Text(verbatim: "\(L10n.text("Unverified after exit")) · \(port)").foregroundStyle(.orange)
        }
        ForEach(snapshot.remainingListeners, id: \.stableKey) { item in
            Text(verbatim: "\(L10n.text("Listening after exit")) · \(item.address) · PID \(item.pid)")
                .foregroundStyle(.orange)
        }
    }
}

private struct ProcessLine: View {
    let pid: Int32
    let reading: ProcessReading?

    var body: some View {
        let unknown = L10n.text("Unknown")
        let cpu = reading?.cpuPercent.map { String(format: "%.1f%%", $0) } ?? unknown
        let memory = reading?.residentBytes.map { $0.formatted(.byteCount(style: .memory)) } ?? unknown
        let uptime = reading.map { Duration.seconds($0.uptime).formatted(.time(pattern: .hourMinuteSecond)) }
            ?? unknown
        let details = [reading?.project, reading?.framework, reading?.origin, reading?.directory]
            .compactMap { $0 }.joined(separator: " · ")
        VStack(alignment: .leading) {
            Text(verbatim: "PID \(pid) · \(L10n.text("Uptime")) \(uptime) · CPU \(cpu) · RAM \(memory)")
            if !details.isEmpty { Text(verbatim: details).lineLimit(2).truncationMode(.middle) }
        }
        .foregroundStyle(.secondary)
        .font(.caption.monospacedDigit())
    }
}
