import DevDockCore
import SwiftUI

struct DiscoveryRow: View {
    @Binding var draft: DiscoveryDraft
    let multiple: Bool
    let saveOne: () -> Void

    var body: some View {
        GroupBox {
            VStack(alignment: .leading, spacing: 8) {
                header
                if draft.expanded {
                    details
                }
            }
            .padding(6)
        }
    }

    private var header: some View {
        HStack(spacing: 8) {
            if multiple {
                Toggle(draft.source.root.lastPathComponent, isOn: $draft.selected).labelsHidden()
            }
            Button {
                draft.expanded.toggle()
            } label: {
                Image(systemName: draft.expanded ? "chevron.down" : "chevron.right")
                    .foregroundStyle(.secondary)
                    .frame(width: 14)
            }
            .buttonStyle(.plain)
            TextField(L10n.text("Name"), text: $draft.name)
            ForEach(draft.source.stacks, id: \.self) { stack in
                Text(stack)
                    .font(.caption2)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(.quaternary, in: Capsule())
            }
            if !draft.rows.isEmpty {
                Text("\(draft.rows.filter(\.selected).count)/\(draft.rows.count)")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .monospacedDigit()
            }
            if multiple {
                Button(L10n.text("Import only this project"), action: saveOne)
            }
        }
    }

    private var details: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(draft.source.root.path)
                .font(.caption)
                .foregroundStyle(.secondary)
                .textSelection(.enabled)
            if draft.rows.isEmpty {
                Text(L10n.text("No suggestion. Services can be added later."))
                    .foregroundStyle(.secondary)
            }
            ForEach($draft.rows) { $row in
                VStack(alignment: .leading, spacing: 3) {
                    HStack {
                        Toggle(row.rule.name, isOn: $row.selected).labelsHidden()
                            .onChange(of: row.selected) { _, enabled in
                                if enabled { draft.selected = true }
                            }
                        TextField(L10n.text("Name"), text: $row.rule.name).frame(width: 120)
                        TextField(L10n.text("Shell command"), text: $row.rule.command, axis: .vertical)
                            .font(.body.monospaced())
                        TextField(L10n.text("Default TCP port"), text: $row.port).frame(width: 112)
                    }
                    if row.scriptPreview != nil || row.rule.relativeWorkingDirectory != nil {
                        HStack(spacing: 8) {
                            if let dir = row.rule.relativeWorkingDirectory, !dir.isEmpty {
                                Text(verbatim: "\(dir)/")
                                    .font(.caption2.monospaced())
                                    .foregroundStyle(.secondary)
                            }
                            if let preview = row.scriptPreview {
                                Text(verbatim: "→ \(preview)")
                                    .font(.caption2.monospaced())
                                    .foregroundStyle(.secondary)
                                    .lineLimit(1)
                                    .truncationMode(.tail)
                            }
                        }
                        .padding(.leading, 26)
                    }
                }
            }
            HStack {
                Button(L10n.text("Add Service"), systemImage: "plus") {
                    draft.addEmptyRow()
                }
                .controlSize(.small)
                Spacer()
                if !draft.source.composePorts.isEmpty {
                    let ports = draft.source.composePorts.map(String.init).joined(separator: ", ")
                    Text("\(L10n.text("Compose host ports")) · \(ports)").font(.caption)
                }
            }
        }
    }
}
