import SwiftUI

@main
struct DevDockApp: App {
    @NSApplicationDelegateAdaptor(DevDockDelegate.self) private var delegate
    @AppStorage(L10n.preferenceKey) private var appLanguage = AppLanguage.system.rawValue

    var body: some Scene {
        Window("DevDock", id: "workspace") {
            WorkspaceView(model: delegate.model)
                .id(appLanguage)
                .frame(minWidth: 780, minHeight: 480)
        }

        MenuBarExtra {
            WorkspaceMenu(model: delegate.model)
                .id(appLanguage)
        } label: {
            RunningBadge(model: delegate.model)
        }
        .menuBarExtraStyle(.window)

        Settings {
            SettingsView(model: delegate.model)
                .id(appLanguage)
        }
    }
}
