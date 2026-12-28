import DevDockCore
import SwiftUI

@main
struct DevDockApp: App {
    var body: some Scene {
        WindowGroup("DevDock") {
            ContentView()
                .frame(minWidth: 820, minHeight: 540)
        }

        MenuBarExtra("DevDock", systemImage: "server.rack") {
            Text("DevDock v0.1.0")
            Divider()
            Button("Quit") {
                NSApplication.shared.terminate(nil)
            }
            .keyboardShortcut("q")
        }
    }
}

private struct ContentView: View {
    var body: some View {
        ContentUnavailableView(
            "DevDock",
            systemImage: "server.rack",
            description: Text("Local project, port, and terminal manager scaffold.")
        )
        .padding()
    }
}
