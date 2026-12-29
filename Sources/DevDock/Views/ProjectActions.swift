import UniformTypeIdentifiers
import AppKit
import DevDockCore
import SwiftUI

struct ProjectActions: View {
    let project: ProjectDefinition
    let model: WorkspaceModel
    @AppStorage("editor") private var editor = "/Applications/Visual Studio Code.app"
    private var root: URL { URL(fileURLWithPath: project.rootPath, isDirectory: true) }
    private var favorite: Bool { model.favorites.contains(project.id.uuidString) }

    var body: some View {
        HStack {
            Button(L10n.text("Favorite"), systemImage: favorite ? "star.fill" : "star") {
                if favorite {
                    model.favorites.remove(project.id.uuidString)
                } else {
                    model.favorites.insert(project.id.uuidString)
                }
            }
            Button("Finder", systemImage: "folder") { NSWorkspace.shared.open(root) }
            Button(L10n.text("Editor"), systemImage: "chevron.left.forwardslash.chevron.right") {
                if FileManager.default.fileExists(atPath: editor) { openEditor() } else { chooseEditor() }
            }
            Button(L10n.text("Choose Editor"), systemImage: "ellipsis.circle", action: chooseEditor)
                .labelStyle(.iconOnly)
                .help(L10n.text("Choose Editor"))
            Button(L10n.text("Copy Path"), systemImage: "doc.on.doc") { Self.copy(project.rootPath) }
        }
    }

    private func chooseEditor() {
        let panel = NSOpenPanel()
        panel.directoryURL = URL(fileURLWithPath: "/Applications")
        panel.allowedContentTypes = [.applicationBundle]
        if panel.runModal() == .OK, let app = panel.url {
            editor = app.path
            openEditor()
        }
    }

    private func openEditor() {
        Task {
            do {
                _ = try await NSWorkspace.shared.open(
                    [root], withApplicationAt: URL(fileURLWithPath: editor), configuration: .init()
                )
            } catch { model.message = error.localizedDescription }
        }
    }

    static func copy(_ value: String) {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(value, forType: .string)
    }
}
