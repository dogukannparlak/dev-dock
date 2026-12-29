import SwiftUI

@main
struct DevDockApp: App {
    @NSApplicationDelegateAdaptor(DevDockDelegate.self) private var delegate

    var body: some Scene {
        Window("DevDock", id: "workspace") {
            WorkspaceView(model: delegate.model)
                .frame(minWidth: 780, minHeight: 480)
        }

        MenuBarExtra {
            WorkspaceMenu(model: delegate.model)
        } label: {
            RunningBadge(model: delegate.model)
        }
        .menuBarExtraStyle(.window)

        Settings {
            SettingsView(model: delegate.model)
        }
    }
}
