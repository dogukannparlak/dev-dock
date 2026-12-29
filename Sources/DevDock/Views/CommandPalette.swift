import DevDockCore
import SwiftUI

struct CommandPalette: View {
    let model: WorkspaceModel
    @State private var query = ""
    @Environment(\.dismiss) private var dismiss
    @FocusState private var focused: Bool

    var body: some View {
        VStack(alignment: .leading) {
            TextField(L10n.text("Search actions"), text: $query)
                .focused($focused)
                .onSubmit { actions.first?.run() }
            List(actions) { action in
                Button(action.title, action: action.run).buttonStyle(.plain)
            }
            Picker(L10n.text("Global port shortcut"), selection: Binding(
                get: { model.shortcut.selection }, set: { model.shortcut.register($0) }
            )) {
                ForEach(PortShortcut.choices.indices, id: \.self) { index in
                    Text(PortShortcut.choices[index]).tag(index)
                }
            }
            if model.shortcut.unavailable { Text(L10n.text("Shortcut unavailable")).foregroundStyle(.red) }
            Button(L10n.text("Close")) { dismiss() }.keyboardShortcut(.cancelAction)
        }
        .padding()
        .frame(width: 520, height: 400)
        .onAppear { focused = true }
    }

    private struct Action: Identifiable {
        let id = UUID()
        let title: String
        let run: () -> Void
    }

    private var actions: [Action] {
        var items = [Action(title: L10n.text("Ports")) {
            dismiss()
            model.shortcut.open?()
        }]
        for project in model.projects {
            items.append(Action(title: project.name) {
                dismiss()
                model.selectedProject = project.id
            })
            items.append(Action(title: project.name + " · Finder") {
                dismiss()
                NSWorkspace.shared.open(URL(fileURLWithPath: project.rootPath))
            })
            for rule in project.services {
                let title = project.name + " · " + rule.name + " · "
                let snapshot = model.snapshot(project: project, rule: rule)
                if snapshot.state.isActive {
                    items.append(Action(title: title + L10n.text("Stop")) {
                        dismiss()
                        Task { await model.stop(project: project, rule: rule) }
                    })
                    items.append(Action(title: title + L10n.text("Restart")) {
                        dismiss()
                        Task { await model.restart(project: project, rule: rule) }
                    })
                } else {
                    items.append(Action(title: title + L10n.text("Start")) {
                        dismiss()
                        Task { await model.start(project: project, rule: rule) }
                    })
                }
                if let url = rule.browserURL(for: snapshot) {
                    items.append(Action(title: title + L10n.text("Open in Browser")) {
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
