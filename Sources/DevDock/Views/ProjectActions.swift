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
    private var webTargets: [(rule: ServiceRule, url: URL)] {
        project.services.compactMap { rule in
            let snapshot = model.snapshot(project: project, rule: rule)
            guard let url = rule.browserURL(for: snapshot) else { return nil }
            return (rule, url)
        }
    }

    var body: some View {
        HStack {
            Button(L10n.text("Favorite"), systemImage: favorite ? "star.fill" : "star") {
                if favorite {
                    model.favorites.remove(project.id.uuidString)
                } else {
                    model.favorites.insert(project.id.uuidString)
                }
            }
            if webTargets.count == 1, let target = webTargets.first {
                Link(destination: target.url) {
                    Label(L10n.text("Open"), systemImage: "globe")
                }
                .help(target.url.absoluteString)
            } else if webTargets.count > 1 {
                Menu(L10n.text("Open"), systemImage: "globe") {
                    ForEach(webTargets, id: \.rule.id) { target in
                        Button("\(target.rule.name) · \(target.url.absoluteString)") {
                            NSWorkspace.shared.open(target.url)
                        }
                    }
                }
            }
            Button("Finder", systemImage: "folder") { NSWorkspace.shared.open(root) }
            Button(L10n.text("Editor"), systemImage: "chevron.left.forwardslash.chevron.right") {
                if FileManager.default.fileExists(atPath: editor) {
                    openEditor()
                } else {
                    chooseEditor(openAfter: true)
                }
            }
            Button(L10n.text("Choose Editor"), systemImage: "ellipsis.circle") {
                chooseEditor(openAfter: false)
            }
            .labelStyle(.iconOnly)
            .help(L10n.text("Choose Editor"))
            CopyButton(title: L10n.text("Copy Path"), value: project.rootPath)
        }
    }

    private func chooseEditor(openAfter: Bool) {
        let panel = NSOpenPanel()
        panel.directoryURL = URL(fileURLWithPath: "/Applications")
        panel.allowedContentTypes = [.applicationBundle]
        if panel.runModal() == .OK, let app = panel.url {
            editor = app.path
            if openAfter { openEditor() }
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

struct CopyButton: View {
    let title: String
    let value: String
    var iconOnly = false
    var disabled = false
    @State private var copied = false
    @State private var resetTask: Task<Void, Never>?

    var body: some View {
        Button(copied ? L10n.text("Copied") : title, systemImage: copied ? "checkmark" : "doc.on.doc") {
            ProjectActions.copy(value)
            copied = true
            resetTask?.cancel()
            resetTask = Task {
                try? await Task.sleep(for: .milliseconds(1500))
                if !Task.isCancelled { copied = false }
            }
        }
        .disabled(disabled)
        .help(copied ? L10n.text("Copied") : title)
        .modifier(CopyButtonStyle(iconOnly: iconOnly))
        .onDisappear { resetTask?.cancel() }
    }
}

private struct CopyButtonStyle: ViewModifier {
    let iconOnly: Bool

    func body(content: Content) -> some View {
        if iconOnly {
            content.labelStyle(.iconOnly)
        } else {
            content
        }
    }
}
