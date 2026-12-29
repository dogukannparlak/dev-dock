import AppKit

@MainActor
final class DevDockDelegate: NSObject, NSApplicationDelegate {
    let model = WorkspaceModel()

    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        Task {
            let active = await model.supervisor.activeKeys()
            if !active.isEmpty {
                let alert = NSAlert()
                alert.messageText = L10n.text("Stop services and quit?")
                alert.informativeText = L10n.text("DevDock will stop its running services before quitting.")
                alert.addButton(withTitle: L10n.text("Stop and Quit"))
                alert.addButton(withTitle: L10n.text("Cancel"))
                guard alert.runModal() == .alertFirstButtonReturn else {
                    sender.reply(toApplicationShouldTerminate: false)
                    return
                }
            }
            let stopped = await model.prepareToQuit()
            sender.reply(toApplicationShouldTerminate: stopped)
        }
        return .terminateLater
    }
}
