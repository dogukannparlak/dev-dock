import Foundation

public struct ProjectManifest: Codable, Equatable, Sendable {
    public static let maximumBytes = 1_048_576

    public let schemaVersion: Int
    public let name: String
    public let notes: String?
    public let services: [ManifestService]

    public init(schemaVersion: Int, name: String, notes: String? = nil, services: [ManifestService]) {
        self.schemaVersion = schemaVersion
        self.name = name
        self.notes = notes
        self.services = services
    }

    public static func decode(_ data: Data) throws -> Self {
        guard data.count <= maximumBytes else { throw ManifestError.fileTooLarge }
        guard let fields = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              Set(fields.keys).isSubset(of: ["schemaVersion", "name", "notes", "services"]),
              let rows = fields["services"] as? [[String: Any]],
              rows.allSatisfy({ Set($0.keys).isSubset(of: ManifestService.fields) }),
              let manifest = try? JSONDecoder().decode(Self.self, from: data) else {
            throw ManifestError.invalidFile
        }
        guard manifest.schemaVersion == 1 else { throw ManifestError.unsupportedVersion }
        return manifest
    }

    public static func export(_ project: ProjectDefinition) throws -> Data {
        let trimmedNotes = project.notes?.trimmingCharacters(in: .whitespacesAndNewlines)
        let manifest = Self(
            schemaVersion: 1,
            name: project.name,
            notes: trimmedNotes?.isEmpty == true ? nil : trimmedNotes,
            services: project.services.map(ManifestService.init)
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
        let fields = [name, notes].compactMap { $0 } + services.flatMap { service in
            [service.name, service.command, service.workingDirectory, service.portVariable,
             service.browserTemplate, service.readinessLog, service.readinessPath].compactMap { $0 }
        }
        guard !values.contains(where: { value in fields.contains { $0.contains(value) } }) else {
            throw ManifestError.containsLocalValue
        }
    }
}
