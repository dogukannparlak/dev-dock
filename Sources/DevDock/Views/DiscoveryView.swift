import DevDockCore
import SwiftUI

struct DiscoveryView: View {
    let folder: URL?
    let tracked: [String]
    let save: ([ProjectDefinition]) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var drafts: [DiscoveryDraft] = []
    @State private var unreadable: [URL] = []
    @State private var loading = true
    @State private var error: String?
    @AppStorage("scannerRoots") private var extraRoots = Data()

    private var roots: [URL] {
        let paths = (try? JSONDecoder().decode([String].self, from: extraRoots)) ?? []
        let standard = URL.homeDirectory.appending(path: "Documents/Projects", directoryHint: .isDirectory)
        return [standard] + paths.map { URL(fileURLWithPath: $0, isDirectory: true) }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(L10n.text(folder == nil ? "Scan Workspace" : "Review Import")).font(.title2)
            Text(L10n.text("Review suggested commands before saving. Nothing will run during import."))
            if folder == nil {
                HStack {
                    Menu(L10n.text("Scan roots")) {
                        ForEach(roots, id: \.path) { root in
                            if root.path == roots.first?.path {
                                Text(root.path)
                            } else {
                                Button("\(L10n.text("Remove root")) · \(root.path)") {
                                    update(roots.filter { $0.path != root.path })
                                }
                            }
                        }
                    }
                    Button(L10n.text("Add root"), action: addRoot)
                    Button(L10n.text("Select all")) {
                        for index in drafts.indices { drafts[index].selected = true }
                    }
                }
                .disabled(loading)
            }
            if loading {
                ProgressView().frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 12) {
                        ForEach(unreadable, id: \.path) { root in
                            Text("\(L10n.text("Cannot scan folder")) · \(root.path)").foregroundStyle(.red)
                        }
                        if drafts.isEmpty { Text(L10n.text("No new projects found.")) }
                        ForEach($drafts) { $draft in
                            DiscoveryRow(draft: $draft, multiple: folder == nil) {
                                submit([draft])
                            }
                        }
                    }
                }
            }
            if let error { Text(error).foregroundStyle(.red) }
            HStack {
                Spacer()
                Button(L10n.text("Cancel")) { dismiss() }.keyboardShortcut(.cancelAction)
                Button("\(L10n.text("Save")) (\(drafts.filter(\.selected).count))") {
                    submit(drafts.filter(\.selected))
                }
                .disabled(loading || !drafts.contains(where: \.selected))
                .keyboardShortcut(.defaultAction)
            }
        }
        .padding(24)
        .frame(width: 720, height: 520)
        .task(id: extraRoots, scan)
    }

    private func addRoot() {
        guard let root = DiscoveryRequest.chooseFolder(),
              !roots.contains(where: { $0.path == root.path }) else { return }
        update(roots + [root])
    }

    private func update(_ folders: [URL]) {
        if let data = try? JSONEncoder().encode(folders.dropFirst().map(\.path)) { extraRoots = data }
    }

    private func scan() async {
        loading = true
        let results: [ProjectDiscovery]
        if let folder {
            results = await Task.detached { [ProjectDiscovery(root: folder)] }.value
        } else {
            let work = Task.detached(priority: .userInitiated) { [roots, tracked] in
                WorkspaceScan(roots: roots, excluding: tracked)
            }
            let result = await withTaskCancellationHandler { await work.value } onCancel: { work.cancel() }
            guard !Task.isCancelled else { return }
            unreadable = result.unreadable
            results = result.discoveries
        }
        let edits = Dictionary(uniqueKeysWithValues: drafts.map { ($0.id, $0) })
        drafts = results.map { edits[$0.root.path] ?? DiscoveryDraft($0, selected: folder != nil) }
        loading = false
    }

    private func submit(_ selected: [DiscoveryDraft]) {
        var projects: [ProjectDefinition] = []
        for draft in selected {
            do {
                projects.append(try draft.project())
            } catch {
                self.error = draft.name + " · " + ManifestFiles.message(error)
                return
            }
        }
        save(projects)
    }
}
