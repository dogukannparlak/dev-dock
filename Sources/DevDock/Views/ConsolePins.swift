import DevDockCore
import SwiftUI

struct ConsolePins: View {
    let model: WorkspaceModel

    var body: some View {
        if !model.pinnedConsoles.isEmpty {
            HStack(alignment: .top) {
                ForEach(model.pinnedConsoles, id: \.self) { key in
                    if let project = model.projects.first(where: { $0.id == key.projectID }),
                       let rule = project.services.first(where: { $0.id == key.serviceID }) {
                        GroupBox {
                            ConsoleView(project: project, rule: rule, model: model)
                        } label: {
                            HStack {
                                Text("\(project.name) · \(rule.name)").lineLimit(1)
                                Spacer()
                                Button(L10n.text("Unpin output"), systemImage: "pin.slash") {
                                    model.pinnedConsoles.removeAll { $0 == key }
                                }
                                .labelStyle(.iconOnly)
                            }
                        }
                        .frame(maxWidth: .infinity)
                    }
                }
            }
            .padding(8)
            .background(.bar)
        }
    }
}

struct PinConsoleButton: View {
    let model: WorkspaceModel
    let key: ServiceRunKey

    var body: some View {
        let pinned = model.pinnedConsoles.contains(key)
        let title = L10n.text(pinned ? "Unpin output" : "Pin output")
        Button(title, systemImage: pinned ? "pin.slash" : "pin") {
            if pinned {
                model.pinnedConsoles.removeAll { $0 == key }
            } else if model.pinnedConsoles.count < 3 {
                model.pinnedConsoles.append(key)
            }
        }
        .disabled(!pinned && model.pinnedConsoles.count >= 3)
        .help(title)
    }
}
