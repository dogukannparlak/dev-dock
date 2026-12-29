import Foundation

public struct ProjectManifest: Codable, Equatable, Sendable {
    public static let maximumBytes = 1_048_576

    public let schemaVersion: Int
    public let name: String
    public let notes: LocalizedNote?
    public let services: [ManifestService]
    public let setup: [ManifestSetupStep]?
    public let builds: [ManifestBuildRule]?

    public init(
        schemaVersion: Int,
        name: String,
        notes: LocalizedNote? = nil,
        services: [ManifestService],
        setup: [ManifestSetupStep]? = nil,
        builds: [ManifestBuildRule]? = nil
    ) {
        self.schemaVersion = schemaVersion
        self.name = name
        self.notes = notes?.isEmpty == true ? nil : notes
        self.services = services
        self.setup = setup?.isEmpty == true ? nil : setup
        self.builds = builds?.isEmpty == true ? nil : builds
    }

    public static func decode(_ data: Data) throws -> Self {
        guard data.count <= maximumBytes else { throw ManifestError.fileTooLarge }
        guard let fields = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              Set(fields.keys).isSubset(of: ["schemaVersion", "name", "notes", "services", "setup", "builds"]),
              let rows = fields["services"] as? [[String: Any]],
              rows.allSatisfy({ Set($0.keys).isSubset(of: ManifestService.fields) }) else {
            throw ManifestError.invalidFile
        }
        if let setupRows = fields["setup"] as? [[String: Any]],
           !setupRows.allSatisfy({ Set($0.keys).isSubset(of: ManifestSetupStep.fields) }) {
            throw ManifestError.invalidFile
        }
        if let buildRows = fields["builds"] as? [[String: Any]],
           !buildRows.allSatisfy({ Set($0.keys).isSubset(of: ManifestBuildRule.fields) }) {
            throw ManifestError.invalidFile
        }
        guard let manifest = try? JSONDecoder().decode(Self.self, from: data) else {
            throw ManifestError.invalidFile
        }
        guard manifest.schemaVersion == 1 else { throw ManifestError.unsupportedVersion }
        return manifest
    }

    public static func export(_ project: ProjectDefinition) throws -> Data {
        let exportNotes = project.notes?.isEmpty == true ? nil : project.notes
        let manifest = Self(
            schemaVersion: 1,
            name: project.name,
            notes: exportNotes,
            services: project.services.map(ManifestService.init),
            setup: project.setup.isEmpty ? nil : project.setup.map(ManifestSetupStep.init),
            builds: project.builds.isEmpty ? nil : project.builds.map(ManifestBuildRule.init)
        )
        try manifest.checkExportValues(project)
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        let data = try encoder.encode(manifest)
        guard data.count <= maximumBytes else { throw ManifestError.fileTooLarge }
        return data
    }

    private func checkExportValues(_ project: ProjectDefinition) throws {
        var values = Set(project.services.flatMap { $0.environment.values }.filter { !$0.isEmpty })
        let root = URL(fileURLWithPath: project.rootPath, isDirectory: true)
            .standardizedFileURL.resolvingSymlinksInPath()
        for rule in project.services where rule.loadEnvironmentFiles {
            let directory = try LaunchConfiguration.workingDirectory(
                root: root, relative: rule.relativeWorkingDirectory
            )
            let resolved = try LaunchEnvironment.resolve(
                root: root, directory: directory, rule: rule, port: nil, inherited: [:]
            )
            values.formUnion(resolved.redactedValues)
        }
        let fields = [name] + (notes?.allValues ?? []) + services.flatMap { service in
            [service.name, service.command, service.workingDirectory, service.portVariable,
             service.browserTemplate, service.readinessLog, service.readinessPath].compactMap { $0 }
        }
        guard !values.contains(where: { value in fields.contains { $0.contains(value) } }) else {
            throw ManifestError.containsLocalValue
        }
    }
}
