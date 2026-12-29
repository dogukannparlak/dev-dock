import SwiftUI

@main
struct DevDockApp: App {
    @NSApplicationDelegateAdaptor(DevDockDelegate.self) private var delegate

    var body: some Scene {
        Window("DevDock", id: "workspace") {
            WorkspaceView(model: delegate.model)
                .frame(minWidth: 780, minHeight: 480)
        }

        MenuBarExtra("DevDock", systemImage: "server.rack") {
            WorkspaceMenu(model: delegate.model)
        }
    }
}
