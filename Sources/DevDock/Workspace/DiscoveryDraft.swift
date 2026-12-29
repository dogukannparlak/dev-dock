import AppKit
import DevDockCore
import Foundation
import Observation

struct DiscoveryRequest: Identifiable {
    let id = UUID()
    let folder: URL?

    @MainActor static func chooseFolder() -> URL? {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        guard panel.runModal() == .OK else { return nil }
        return panel.url?.standardizedFileURL.resolvingSymlinksInPath()
    }
}

struct DiscoveryDraft: Identifiable {
    var id: String { source.root.path }
    let source: ProjectDiscovery
    var name: String
    var selected: Bool
    var expanded: Bool
    var rows: [Row]

    struct Row: Identifiable {
        var id: UUID { rule.id }
        var rule: ServiceRule
        var selected: Bool
        var port: String
        var scriptPreview: String?

        func editedRule() throws -> ServiceRule {
            var value = rule
            let text = port.trimmingCharacters(in: .whitespaces)
            value.defaultPort = Int(text)
            guard text.isEmpty || value.defaultPort != nil else { throw LaunchError.invalidPort }
            return value
        }
    }

    init(_ source: ProjectDiscovery, selected: Bool) {
        self.source = source
        self.name = source.manifestName ?? source.root.lastPathComponent
        self.selected = selected
        self.expanded = selected || !source.rules.isEmpty
        self.rows = source.rules.enumerated().map { index, rule in
            Row(
                rule: rule,
                selected: source.usedManifest || index == 0,
                port: rule.defaultPort.map(String.init) ?? "",
                scriptPreview: source.scriptPreviews[rule.id]
            )
        }
    }

    mutating func addEmptyRow() {
        let rule = ServiceRule(name: "", command: "")
        rows.append(Row(rule: rule, selected: true, port: "", scriptPreview: nil))
        selected = true
        expanded = true
    }

    func project() throws -> ProjectDefinition {
        let rules = try rows.filter(\.selected).map { try $0.editedRule() }
        return try source.reviewed(name: name, rules: rules)
    }
}

@MainActor @Observable
final class DiscoverySession {
    private static let rootsKey = "scannerRootPaths"
    private static let legacyExtraKey = "scannerRoots"

    var roots: [URL] {
        didSet { persistRoots() }
    }
    var drafts: [DiscoveryDraft] = []
    var unreadable: [URL] = []
    var trackedCount = 0
    var hasScanned = false
    var isScanning = false
    var query = ""
    var onlyWithSuggestions = false

    init() {
        if let saved = UserDefaults.standard.stringArray(forKey: Self.rootsKey) {
            self.roots = saved.map { URL(fileURLWithPath: $0, isDirectory: true) }
        } else {
            let standard = URL.homeDirectory.appending(path: "Documents/Projects", directoryHint: .isDirectory)
            let legacy = UserDefaults.standard.data(forKey: Self.legacyExtraKey)
                .flatMap { try? JSONDecoder().decode([String].self, from: $0) } ?? []
            self.roots = [standard] + legacy.map { URL(fileURLWithPath: $0, isDirectory: true) }
        }
    }

    func addRoot(_ url: URL) {
        let canonical = url.standardizedFileURL.resolvingSymlinksInPath()
        guard !roots.contains(where: { $0.path == canonical.path }) else { return }
        roots.append(canonical)
    }

    func removeRoot(_ url: URL) {
        roots.removeAll { $0.path == url.path }
    }

    func addProjectFolder(_ url: URL, tracked: [String]) {
        let canonical = url.standardizedFileURL.resolvingSymlinksInPath()
        let trackedSet = Set(tracked.map {
            URL(fileURLWithPath: $0).standardizedFileURL.resolvingSymlinksInPath().path
        })
        guard !trackedSet.contains(canonical.path) else { return }
        if let index = drafts.firstIndex(where: { $0.id == canonical.path }) {
            drafts[index].selected = true
            drafts[index].expanded = true
            return
        }
        let discovery = ProjectDiscovery(root: canonical)
        var draft = DiscoveryDraft(discovery, selected: true)
        draft.expanded = true
        drafts.insert(draft, at: 0)
        hasScanned = true
    }

    func scan(tracked: [String]) async {
        guard !isScanning else { return }
        isScanning = true
        let currentRoots = roots
        let work = Task.detached(priority: .userInitiated) {
            WorkspaceScan(roots: currentRoots, excluding: tracked)
        }
        let result = await withTaskCancellationHandler { await work.value } onCancel: { work.cancel() }
        isScanning = false
        guard !Task.isCancelled else { return }
        unreadable = result.unreadable
        trackedCount = result.trackedCount
        let existing = Dictionary(uniqueKeysWithValues: drafts.map { ($0.id, $0) })
        let trackedSet = Set(tracked.map {
            URL(fileURLWithPath: $0).standardizedFileURL.resolvingSymlinksInPath().path
        })
        var merged = result.discoveries.map { existing[$0.root.path] ?? DiscoveryDraft($0, selected: false) }
        // Kullanıcının tekil klasör olarak eklediği ve henüz kaydedilmemiş taslakları koru.
        let scannedIDs = Set(merged.map(\.id))
        let manual = drafts.filter { !scannedIDs.contains($0.id) && !trackedSet.contains($0.id) }
        merged.insert(contentsOf: manual, at: 0)
        drafts = merged
        hasScanned = true
    }

    func removeSaved(_ saved: [ProjectDefinition]) {
        let paths = Set(saved.map {
            URL(fileURLWithPath: $0.rootPath).standardizedFileURL.resolvingSymlinksInPath().path
        })
        drafts.removeAll { paths.contains($0.id) }
        trackedCount += paths.count
    }

    func clear() {
        drafts.removeAll()
        unreadable.removeAll()
        trackedCount = 0
        hasScanned = false
    }

    private func persistRoots() {
        UserDefaults.standard.set(roots.map(\.path), forKey: Self.rootsKey)
    }
}
