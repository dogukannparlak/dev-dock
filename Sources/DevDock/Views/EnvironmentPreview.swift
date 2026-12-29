import DevDockCore
import SwiftUI

struct EnvironmentPreview: View {
    let entries: [LaunchEnvironment.Entry]
    @State private var revealedKey: String?
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(L10n.text("Launch Environment")).font(.title2)
            List(entries) { entry in
                HStack {
                    VStack(alignment: .leading) {
                        Text(entry.key).font(.body.monospaced())
                        Text(source(entry.source)).font(.caption).foregroundStyle(.secondary)
                    }
                    Spacer()
                    Text(revealedKey == entry.key ? entry.value : "••••••")
                        .lineLimit(2)
                    Button(L10n.text(revealedKey == entry.key ? "Hide" : "Reveal")) {
                        revealedKey = revealedKey == entry.key ? nil : entry.key
                    }
                }
            }
            Button(L10n.text("Done")) { dismiss() }
                .keyboardShortcut(.cancelAction)
        }
        .padding(20)
        .frame(width: 570, height: 430)
    }

    private func source(_ source: LaunchEnvironment.Source) -> String {
        switch source {
        case .inherited: L10n.text("Inherited environment")
        case .file(let path): path
        case .service: L10n.text("Service setting")
        case .port: L10n.text("Selected port")
        }
    }
}
