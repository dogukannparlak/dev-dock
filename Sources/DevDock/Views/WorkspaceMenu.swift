import AppKit
import DevDockCore
import SwiftUI

struct WorkspaceMenu: View {
    let model: WorkspaceModel
    @Environment(\.openWindow) private var openWindow

    var body: some View {
        Button(L10n.text("Show Workspace")) { showWorkspace() }
        if !model.projects.isEmpty {
            Divider()
            ForEach(model.projects) { project in
                Menu(project.name) {
                    ForEach(project.services) { rule in
                        let state = model.snapshot(project: project, rule: rule).state
                        if state.isActive {
                            Button("\(L10n.text("Stop")) \(rule.name)") {
                                Task {
                                    await model.stop(project: project, rule: rule)
                                    if model.message != nil { showWorkspace() }
                                }
                            }
                        } else {
                            Button("\(L10n.text("Start")) \(rule.name)") {
                                Task {
                                    await model.start(project: project, rule: rule)
                                    if model.conflict != nil || model.message != nil { showWorkspace() }
                                }
                            }
                        }
                    }
                }
            }
        }
        Divider()
        Button(L10n.text("Quit DevDock")) { NSApp.terminate(nil) }
            .keyboardShortcut("q")
    }

    private func showWorkspace() {
        openWindow(id: "workspace")
        NSApp.activate(ignoringOtherApps: true)
    }
}
