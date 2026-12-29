import Foundation

public struct ManifestService: Codable, Equatable, Sendable {
    static let fields: Set<String> = [
        "id", "name", "command", "workingDirectory", "port", "kind",
        "injectPort", "portVariable", "loadEnvironmentFiles", "startupTimeout",
        "interactive", "autoSelectNextFreePort", "browserTemplate", "readinessPath", "readinessLog"
    ]

    public let id: UUID?
    public let name: String
    public let command: String
    public let workingDirectory: String?
    public let port: Int?
    public let kind: ServiceRule.Kind?
    public let injectPort: Bool?
    public let portVariable: String?
    public let loadEnvironmentFiles: Bool?
    public let interactive: Bool?
    public let autoSelectNextFreePort: Bool?
    public let browserTemplate: String?
    public let readinessPath: String?
    public let readinessLog: String?
    public let startupTimeout: Int?

    init(_ rule: ServiceRule) {
        id = rule.id
        name = rule.name
        command = rule.command
        workingDirectory = rule.relativeWorkingDirectory
        port = rule.defaultPort
        kind = rule.kind
        injectPort = rule.injectPort
        portVariable = rule.portEnvVar
        loadEnvironmentFiles = rule.loadEnvironmentFiles
        browserTemplate = rule.browserTemplate
        readinessPath = rule.readinessPath
        readinessLog = rule.readinessLog
        interactive = rule.interactive
        autoSelectNextFreePort = rule.autoSelectNextFreePort ? true : nil
        startupTimeout = rule.startupTimeout
    }

    func rule(existing: ServiceRule?) -> ServiceRule {
        ServiceRule(
            id: existing?.id ?? id ?? UUID(), name: name.trimmingCharacters(in: .whitespacesAndNewlines),
            command: command, relativeWorkingDirectory: workingDirectory, defaultPort: port,
            portOverride: existing?.portOverride, portEnvVar: portVariable ?? "PORT",
            environment: existing?.environment ?? [:], autoOpenURL: existing?.autoOpenURL ?? false,
            kind: kind ?? .service, injectPort: injectPort ?? true,
            loadEnvironmentFiles: loadEnvironmentFiles ?? false, startupTimeout: startupTimeout ?? 30,
            browserTemplate: browserTemplate, readinessPath: readinessPath,
            readinessLog: readinessLog, interactive: interactive ?? false,
            autoSelectNextFreePort: autoSelectNextFreePort ?? existing?.autoSelectNextFreePort ?? false
        )
    }

    func validate(_ rule: ServiceRule, root: URL, row: Int) throws {
        guard rule.validChecks(port: rule.effectivePort), !rule.name.isEmpty,
              !rule.name.utf8.contains(0), !rule.command.utf8.contains(0),
              !rule.command.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
              (1...600).contains(rule.startupTimeout),
              DotEnv.isValidKey(rule.portEnvVar) else { throw ManifestError.invalidService(row) }
        if let port = rule.effectivePort {
            guard (1...65535).contains(port), rule.kind == .service else { throw ManifestError.invalidService(row) }
        }
        if rule.command.contains("{PORT}") && rule.effectivePort == nil { throw ManifestError.invalidService(row) }
        if rule.portOverride != nil && !rule.canOverridePort { throw ManifestError.invalidService(row) }
        let path = rule.relativeWorkingDirectory ?? ""
        guard !path.hasPrefix("/"), !path.utf8.contains(0),
              (try? LaunchConfiguration.workingDirectory(root: root, relative: path)) != nil else {
            throw ManifestError.invalidService(row)
        }
    }
}
