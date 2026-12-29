import DevDockCore
import SwiftUI

struct DiscoveryView: View {
    let folder: URL?
    let tracked: [String]
    @Bindable var session: DiscoverySession
    let save: ([ProjectDefinition], Bool) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var singleDrafts: [DiscoveryDraft] = []
    @State private var singleLoading = false
    @State private var error: String?

    private var isMultiple: Bool { folder == nil }
    private var loading: Bool { isMultiple ? session.isScanning : singleLoading }

    private var filteredIndices: [Int] {
        let source = isMultiple ? session.drafts : singleDrafts
        let term = session.query.trimmingCharacters(in: .whitespacesAndNewlines)
        return source.indices.filter { index in
            let draft = source[index]
            if isMultiple && session.onlyWithSuggestions && draft.rows.isEmpty { return false }
            guard !term.isEmpty else { return true }
            return draft.name.localizedStandardContains(term)
                || draft.source.root.path.localizedStandardContains(term)
                || draft.source.stacks.contains { $0.localizedStandardContains(term) }
        }
    }

    private var selectedDrafts: [DiscoveryDraft] {
        (isMultiple ? session.drafts : singleDrafts).filter(\.selected)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(L10n.text(isMultiple ? "Scan Workspace" : "Review Import")).font(.title2)
            Text(L10n.text("Review suggested commands before saving. Nothing will run during import."))
                .foregroundStyle(.secondary)
            if isMultiple { toolbar }
            content
            if let error { Text(error).foregroundStyle(.red) }
            footer
        }
        .padding(24)
        .frame(width: 780, height: 560)
        .task {
            if let folder {
                singleLoading = true
                let discovered = await Task.detached { ProjectDiscovery(root: folder) }.value
                singleDrafts = [DiscoveryDraft(discovered, selected: true)]
                singleLoading = false
            }
        }
    }

    private var toolbar: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Menu("\(L10n.text("Scan roots")) (\(session.roots.count))") {
                    if session.roots.isEmpty {
                        Text(L10n.text("No scan roots added."))
                    }
                    ForEach(session.roots, id: \.path) { root in
                        Button("\(L10n.text("Remove root")) · \(root.path)") {
                            session.removeRoot(root)
                        }
                    }
                }
                Button(L10n.text("Add root"), systemImage: "folder.badge.plus") {
                    if let root = DiscoveryRequest.chooseFolder() { session.addRoot(root) }
                }
                Button(L10n.text("Add folder"), systemImage: "plus.rectangle.on.folder") {
                    if let picked = DiscoveryRequest.chooseFolder() {
                        session.addProjectFolder(picked, tracked: tracked)
                    }
                }
                Spacer()
                Button(L10n.text("Scan"), systemImage: "arrow.clockwise") {
                    Task { await session.scan(tracked: tracked) }
                }
                .disabled(session.roots.isEmpty)
                Button(L10n.text("Clear")) { session.clear() }
                    .disabled(session.drafts.isEmpty && session.unreadable.isEmpty)
            }
            .disabled(loading)
            HStack {
                TextField(L10n.text("Search projects"), text: $session.query)
                Toggle(L10n.text("Only with suggestions"), isOn: $session.onlyWithSuggestions)
                    .toggleStyle(.checkbox)
                Button(L10n.text("Select all")) { setFilteredSelection(true) }
                    .disabled(filteredIndices.isEmpty)
                Button(L10n.text("Clear selection")) { setFilteredSelection(false) }
                    .disabled(selectedDrafts.isEmpty)
            }
            if session.hasScanned {
                Text(summaryText)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
    }

    private var content: some View {
        Group {
            if loading {
                ProgressView().frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if isMultiple && !session.hasScanned && session.drafts.isEmpty {
                ContentUnavailableView {
                    Label(L10n.text("Ready to scan"), systemImage: "doc.text.magnifyingglass")
                } description: {
                    Text(L10n.text("Click Scan to discover projects in your roots, or add a folder directly."))
                } actions: {
                    Button(L10n.text("Scan")) {
                        Task { await session.scan(tracked: tracked) }
                    }
                    .disabled(session.roots.isEmpty)
                }
            } else {
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 10) {
                        if isMultiple {
                            ForEach(session.unreadable, id: \.path) { root in
                                Text("\(L10n.text("Cannot scan folder")) · \(root.path)").foregroundStyle(.red)
                            }
                        }
                        if filteredIndices.isEmpty {
                            Text(L10n.text("No new projects found.")).foregroundStyle(.secondary)
                        }
                        ForEach(filteredIndices, id: \.self) { index in
                            let binding = isMultiple ? $session.drafts[index] : $singleDrafts[index]
                            DiscoveryRow(draft: binding, multiple: isMultiple) {
                                submit([binding.wrappedValue], closeAfter: false)
                            }
                        }
                    }
                }
            }
        }
    }

    private var footer: some View {
        HStack {
            Spacer()
            Button(L10n.text("Close")) { dismiss() }.keyboardShortcut(.cancelAction)
            Button("\(L10n.text("Save")) (\(selectedDrafts.count))") {
                submit(selectedDrafts, closeAfter: true)
            }
            .disabled(loading || selectedDrafts.isEmpty)
            .keyboardShortcut(.defaultAction)
        }
    }

    private var summaryText: String {
        let shown = filteredIndices.count
        let total = session.drafts.count
        return [
            "\(shown)/\(total) \(L10n.text("new"))",
            "\(session.trackedCount) \(L10n.text("already tracked"))",
            "\(selectedDrafts.count) \(L10n.text("selected"))"
        ].joined(separator: " · ")
    }

    private func setFilteredSelection(_ value: Bool) {
        for index in filteredIndices {
            session.drafts[index].selected = value
        }
    }

    private func submit(_ selected: [DiscoveryDraft], closeAfter: Bool) {
        error = nil
        var projects: [ProjectDefinition] = []
        for draft in selected {
            do {
                projects.append(try draft.project())
            } catch {
                self.error = draft.name + " · " + ManifestFiles.message(error)
                return
            }
        }
        if isMultiple { session.removeSaved(projects) }
        save(projects, closeAfter)
    }
}
