import DevDockCore
import SwiftUI

struct DiscoveryRow: View {
    @Binding var draft: DiscoveryDraft
    let multiple: Bool
    let saveOne: () -> Void

    var body: some View {
        GroupBox {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    if multiple {
                        Toggle(draft.source.root.lastPathComponent, isOn: $draft.selected).labelsHidden()
                    }
                    TextField(L10n.text("Name"), text: $draft.name)
                    if multiple {
                        Button(L10n.text("Import only this project"), action: saveOne)
                    }
                }
                Text(draft.source.root.path).foregroundStyle(.secondary).textSelection(.enabled)
                if draft.rows.isEmpty {
                    Text(L10n.text("No suggestion. Services can be added later.")).foregroundStyle(.secondary)
                }
                ForEach($draft.rows) { $row in
                    HStack {
                        Toggle(row.rule.name, isOn: $row.selected).labelsHidden()
                            .onChange(of: row.selected) { _, enabled in
                                if enabled { draft.selected = true }
                            }
                        TextField(L10n.text("Name"), text: $row.rule.name).frame(width: 110)
                        TextField(L10n.text("Shell command"), text: $row.rule.command, axis: .vertical)
                            .font(.body.monospaced())
                        TextField(L10n.text("Default TCP port"), text: $row.port).frame(width: 124)
                    }
                }
                if !draft.source.composePorts.isEmpty {
                    let ports = draft.source.composePorts.map(String.init).joined(separator: ", ")
                    Text("\(L10n.text("Compose host ports")) · \(ports)").font(.caption)
                }
            }
            .padding(6)
        }
    }
}
