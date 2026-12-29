import Foundation

public struct ProjectImportPlan: Identifiable, Sendable {
    public struct Change: Identifiable, Sendable {
        public var id: UUID { after.id }
        public let before: ServiceRule?
        public let after: ServiceRule
    }

    public var id: UUID { project.id }
    public let original: ProjectDefinition?
    public let project: ProjectDefinition
    public let changes: [Change]
    public var hasChanges: Bool { original != project }

    public init(manifest: ProjectManifest, root: URL, existing: ProjectDefinition?) throws {
        let name = manifest.name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty, !name.utf8.contains(0) else { throw ManifestError.invalidProjectName }
        let root = root.standardizedFileURL.resolvingSymlinksInPath()
        let original = existing
        var project = existing ?? ProjectDefinition(name: name, rootPath: root.path)
        project.name = name
        project.notes = manifest.notes?.isEmpty == true ? nil : manifest.notes
        var changes: [Change] = []
        var processed = Set<UUID>()
        var names = Set<String>()
        var ordered: [ServiceRule] = []
        for (index, entry) in manifest.services.enumerated() {
            let row = index + 1
            let serviceName = entry.name.trimmingCharacters(in: .whitespacesAndNewlines)
            guard names.insert(serviceName).inserted else { throw ManifestError.duplicateService(row) }
            let matchingName = project.services.indices.filter { project.services[$0].name == serviceName }
            let matchingID = project.services.firstIndex { entry.id == $0.id }
            let conflictingName = entry.id != nil && matchingName.first != nil && matchingName.first != matchingID
            if matchingName.count > 1 || conflictingName {
                throw ManifestError.duplicateService(row)
            }
            let match = matchingID ?? (entry.id == nil ? matchingName.first : nil)
            let before = match.map { project.services[$0] }
            let after = entry.rule(existing: before)
            guard processed.insert(after.id).inserted else { throw ManifestError.duplicateService(row) }
            try entry.validate(after, root: root, row: row)
            ordered.append(after)
            if before != after { changes.append(Change(before: before, after: after)) }
        }
        let localOnly = project.services.filter { !processed.contains($0.id) }
        project.services = ordered + localOnly
        var importedSetup: [SetupStep] = []
        for entry in manifest.setup ?? [] {
            let match = project.setup.first { $0.id == entry.id || $0.name == entry.name }
            let step = entry.step(existing: match)
            try entry.validate(step, root: root)
            importedSetup.append(step)
        }
        project.setup = importedSetup

        var importedBuilds: [BuildRule] = []
        for entry in manifest.builds ?? [] {
            let match = project.builds.first { $0.id == entry.id || $0.name == entry.name }
            let build = entry.rule(existing: match)
            try entry.validate(build, root: root)
            importedBuilds.append(build)
        }
        project.builds = importedBuilds
        self.original = original
        self.project = project
        self.changes = changes
    }
}
