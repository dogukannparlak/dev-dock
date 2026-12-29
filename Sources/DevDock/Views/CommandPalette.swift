import DevDockCore
import SwiftUI

struct CommandPalette: View {
    let model: WorkspaceModel
    @State private var query = ""
    @State private var selectedID: String?
    @Environment(\.dismiss) private var dismiss
    @FocusState private var focused: Bool

    var body: some View {
        let currentActions = actions
        let activeID = resolvedSelection(in: currentActions)
        VStack(alignment: .leading) {
            TextField(L10n.text("Search actions"), text: $query)
                .focused($focused)
                .onSubmit { runSelected(in: currentActions) }
                .onKeyPress(.downArrow) {
                    moveSelection(delta: 1, in: currentActions)
                    return .handled
                }
                .onKeyPress(.upArrow) {
                    moveSelection(delta: -1, in: currentActions)
                    return .handled
                }
            ScrollViewReader { proxy in
                List(currentActions) { action in
                    Button(action: action.run) {
                        HStack {
                            Text(action.title)
                            Spacer(minLength: 0)
                        }
                        .padding(.horizontal, 6)
                        .padding(.vertical, 4)
                        .contentShape(Rectangle())
                        .background(
                            activeID == action.id ? Color.accentColor.opacity(0.16) : Color.clear,
                            in: RoundedRectangle(cornerRadius: 6)
                        )
                    }
                    .buttonStyle(.plain)
                    .id(action.id)
                }
                .onChange(of: activeID) { _, newID in
                    if let newID { proxy.scrollTo(newID) }
                }
            }
            HStack {
                Spacer()
                Button(L10n.text("Close")) { dismiss() }.keyboardShortcut(.cancelAction)
            }
        }
        .padding()
        .frame(width: 520, height: 400)
        .onAppear {
            focused = true
            selectedID = actions.first?.id
        }
        .onChange(of: query) { _, _ in
            let list = actions
            if let selectedID, list.contains(where: { $0.id == selectedID }) { return }
            selectedID = list.first?.id
        }
    }

    private func resolvedSelection(in list: [Action]) -> String? {
        if let selectedID, list.contains(where: { $0.id == selectedID }) { return selectedID }
        return list.first?.id
    }

    private func moveSelection(delta: Int, in list: [Action]) {
        guard !list.isEmpty else { return }
        let currentIndex = resolvedSelection(in: list).flatMap { id in
            list.firstIndex { $0.id == id }
        } ?? 0
        let nextIndex = (currentIndex + delta + list.count) % list.count
        selectedID = list[nextIndex].id
    }

    private func runSelected(in list: [Action]) {
        let target = resolvedSelection(in: list).flatMap { id in
            list.first { $0.id == id }
        } ?? list.first
        target?.run()
    }

    private struct Action: Identifiable {
        let id: String
        let title: String
        let run: () -> Void
    }

    private var actions: [Action] {
        var items = [Action(id: "global:ports", title: L10n.text("Ports")) {
            dismiss()
            model.shortcut.open?()
        }]
        for project in model.projects {
            let pid = project.id.uuidString
            items.append(Action(id: "project:\(pid):select", title: project.name) {
                dismiss()
                model.selectedProject = project.id
            })
            items.append(Action(id: "project:\(pid):finder", title: project.name + " · Finder") {
                dismiss()
                NSWorkspace.shared.open(URL(fileURLWithPath: project.rootPath))
            })
            for rule in project.services {
                let sid = rule.id.uuidString
                let title = project.name + " · " + rule.name + " · "
                let snapshot = model.snapshot(project: project, rule: rule)
                if snapshot.state.isActive {
                    items.append(Action(id: "service:\(pid):\(sid):stop", title: title + L10n.text("Stop")) {
                        dismiss()
                        Task { await model.stop(project: project, rule: rule) }
                    })
                    items.append(Action(id: "service:\(pid):\(sid):restart", title: title + L10n.text("Restart")) {
                        dismiss()
                        Task { await model.restart(project: project, rule: rule) }
                    })
                } else {
                    items.append(Action(id: "service:\(pid):\(sid):start", title: title + L10n.text("Start")) {
                        dismiss()
                        Task { await model.start(project: project, rule: rule) }
                    })
                }
                if let url = rule.browserURL(for: snapshot) {
                    items.append(Action(id: "service:\(pid):\(sid):open", title: title + L10n.text("Open in Browser")) {
                        dismiss()
                        NSWorkspace.shared.open(url)
                    })
                }
            }
        }
        let terms = query.split(separator: " ").map(String.init)
        return items.filter { item in terms.allSatisfy { item.title.localizedStandardContains($0) } }
    }
}
