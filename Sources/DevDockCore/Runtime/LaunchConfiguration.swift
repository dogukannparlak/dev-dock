import Foundation

struct LaunchConfiguration {
    let directory: URL
    let command: String
    let port: Int?
    let environment: LaunchEnvironment

    init(project: ProjectDefinition, rule: ServiceRule, override: Int?) throws {
        guard !rule.command.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
              !rule.command.utf8.contains(0) else { throw LaunchError.invalidCommand }
        let root = URL(fileURLWithPath: project.rootPath, isDirectory: true)
            .standardizedFileURL.resolvingSymlinksInPath()
        let directory = try Self.workingDirectory(root: root, relative: rule.relativeWorkingDirectory)
        let requested = override ?? rule.effectivePort
        if let requested {
            guard (1...65535).contains(requested), rule.kind == .service else { throw LaunchError.invalidPort }
        }
        if override != nil || rule.portOverride != nil {
            guard rule.canOverridePort else { throw LaunchError.portOverrideUnavailable }
        }
        if rule.command.contains("{PORT}") && requested == nil { throw LaunchError.missingPort }
        guard rule.validChecks(port: requested) else { throw LaunchError.invalidChecks }
        self.directory = directory
        self.port = requested
        self.command = requested.map { rule.command.replacingOccurrences(of: "{PORT}", with: String($0)) }
            ?? rule.command
        self.environment = try .resolve(
            root: root, directory: directory, rule: rule, port: requested,
            inherited: ProcessInfo.processInfo.environment
        )
    }

    static func workingDirectory(root: URL, relative: String?) throws -> URL {
        let directory = root.appendingPathComponent(relative ?? "", isDirectory: true)
            .standardizedFileURL.resolvingSymlinksInPath()
        guard directory.pathComponents.starts(with: root.pathComponents),
              (try? directory.resourceValues(forKeys: [.isDirectoryKey]).isDirectory) == true else {
            throw LaunchError.invalidWorkingDirectory
        }
        return directory
    }
}
