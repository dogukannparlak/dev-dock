import AppKit
import DevDockCore
import SwiftUI

struct RunningBadge: View {
    let model: WorkspaceModel

    var body: some View {
        let count = model.snapshots.values.filter {
            switch $0.state {
            case .running, .starting: return true
            default: return false
            }
        }.count
        Text("\(Image(systemName: "server.rack")) \(count)")
    }
}

struct WorkspaceMenu: View {
    let model: WorkspaceModel
    @State private var query = ""
    @Environment(\.openWindow) private var openWindow

    private var searchTerms: [String] {
        query.split(separator: " ").map(String.init)
    }

    private func matches(_ project: ProjectDefinition) -> Bool {
        guard !searchTerms.isEmpty else { return true }
        let fields = [project.name] + project.services.flatMap { rule -> [String] in
            var values = [rule.name]
            if let port = rule.effectivePort { values.append(String(port)) }
            return values
        }
        return searchTerms.allSatisfy { term in
            fields.contains { $0.localizedStandardContains(term) }
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Button(L10n.text("Show Workspace")) { showWorkspace() }
                Spacer()
                Button(L10n.text("Ports")) {
                    model.showPorts = true
                    showWorkspace()
                }
            }
            TextField(L10n.text("Filter projects or ports"), text: $query)
                .textFieldStyle(.roundedBorder)
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 8) {
                    PinnedPortsView(model: model, searchTerms: searchTerms)
                    ForEach([true, false], id: \.self) { featured in
                        ForEach(model.projects.filter { isFeatured($0) == featured && matches($0) }) { project in
                            Divider()
                            Text(project.name).font(.headline)
                            ForEach(project.services) { rule in
                                ServiceActions(model: model, project: project, rule: rule, show: showWorkspace)
                            }
                        }
                    }
                }
            }
            .frame(maxHeight: 400)
            Divider()
            Button(L10n.text("Quit DevDock")) { NSApp.terminate(nil) }.keyboardShortcut("q")
        }
        .padding()
        .frame(width: 390)
        .fixedSize(horizontal: false, vertical: true)
    }

    private func isFeatured(_ project: ProjectDefinition) -> Bool {
        model.favorites.contains(project.id.uuidString)
            || project.services.contains { model.snapshot(project: project, rule: $0).state.isActive }
    }

    private func showWorkspace() {
        openWindow(id: "workspace")
        NSApp.activate(ignoringOtherApps: true)
    }
}

struct ServiceActions: View {
    let model: WorkspaceModel
    let project: ProjectDefinition
    let rule: ServiceRule
    let show: () -> Void

    var body: some View {
        let snapshot = model.snapshot(project: project, rule: rule)
        HStack {
            Text(rule.name).lineLimit(1)
            Spacer()
            Text(L10n.status(snapshot.state)).foregroundStyle(.secondary)
            if let url = rule.browserURL(for: snapshot) {
                Link(destination: url) { Label(L10n.text("Open in Browser"), systemImage: "globe") }
            }
            if snapshot.state.isActive {
                Button(L10n.text("Restart"), systemImage: "arrow.clockwise") {
                    perform { await model.restart(project: project, rule: rule) }
                }
                Button(L10n.text("Stop"), systemImage: "stop.fill") {
                    perform { await model.stop(project: project, rule: rule) }
                }
            } else {
                Button(L10n.text("Start"), systemImage: "play.fill") {
                    perform { await model.start(project: project, rule: rule) }
                }
                .disabled(!model.canStart(projectID: project.id) || model.conflict != nil)
            }
        }
        .labelStyle(.iconOnly)
        .disabled(snapshot.state == .stopping || model.isRestarting(project: project, rule: rule))
    }

    private func perform(_ action: @escaping @MainActor () async -> Void) {
        Task {
            await action()
            if model.conflict != nil || model.message != nil { show() }
        }
    }
}
