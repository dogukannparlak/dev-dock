import AppKit
import SwiftUI

struct ManifestExportView: View {
    struct Draft: Identifiable {
        let id = UUID()
        let data: Data
        let directory: URL
        var managedProjectID: UUID?
    }

    let draft: Draft
    @Environment(\.dismiss) private var dismiss
    @State private var error: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(L10n.text("Review Export")).font(.title2)
            Text(L10n.text("Review command text for inline secrets before saving."))
            Text(L10n.text("Environment files and values are excluded."))
            ScrollView {
                Text(verbatim: String(data: draft.data, encoding: .utf8) ?? "")
                    .font(.body.monospaced())
                    .textSelection(.enabled)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            if let error { Text(error).foregroundStyle(.red) }
            HStack {
                Spacer()
                Button(L10n.text("Cancel")) { dismiss() }.keyboardShortcut(.cancelAction)
                Button(L10n.text("Save JSON")) {
                    do {
                        if let projectID = draft.managedProjectID {
                            let file = try ManifestFiles.managed.create(draft.data, for: projectID)
                            dismiss()
                            NSWorkspace.shared.activateFileViewerSelecting([file])
                        } else if try ManifestFiles.save(draft.data, in: draft.directory) {
                            dismiss()
                        }
                    } catch {
                        self.error = ManifestFiles.message(error)
                    }
                }
            }
        }
        .padding(22)
        .frame(width: 640, height: 510)
    }
}
