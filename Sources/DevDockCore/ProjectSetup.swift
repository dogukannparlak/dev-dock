import Foundation

/// Proje çalıştırılmadan önce doğrulanıp gerekirse kurulabilen idempotent önkoşul adımı.
public struct SetupStep: Identifiable, Codable, Hashable, Sendable {
    public let id: UUID
    public var name: String
    public var check: String
    public var install: String?
    public var openApp: String?
    public var relativeWorkingDirectory: String?
    public var timeout: Int

    public init(
        id: UUID = UUID(),
        name: String,
        check: String,
        install: String? = nil,
        openApp: String? = nil,
        relativeWorkingDirectory: String? = nil,
        timeout: Int = 300
    ) {
        self.id = id
        self.name = name
        self.check = check
        self.install = install
        self.openApp = openApp
        self.relativeWorkingDirectory = relativeWorkingDirectory
        self.timeout = timeout
    }

    private enum CodingKeys: String, CodingKey {
        case id, name, check, install, openApp, relativeWorkingDirectory, timeout
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decodeIfPresent(UUID.self, forKey: .id) ?? UUID()
        name = try container.decode(String.self, forKey: .name)
        check = try container.decode(String.self, forKey: .check)
        install = try container.decodeIfPresent(String.self, forKey: .install)
        openApp = try container.decodeIfPresent(String.self, forKey: .openApp)
        relativeWorkingDirectory = try container.decodeIfPresent(String.self, forKey: .relativeWorkingDirectory)
        timeout = try container.decodeIfPresent(Int.self, forKey: .timeout) ?? 300
    }
}

/// Proje içinde sürüm/tarih etiketli build alma, kurulu sürümle karşılaştırma ve eski build temizliği kuralı.
public struct BuildRule: Identifiable, Codable, Hashable, Sendable {
    public let id: UUID
    public var name: String
    public var command: String
    public var outputDir: String
    public var artifactPattern: String
    public var installedAppPath: String?
    public var versionFile: String
    public var keepLatest: Int
    public var relativeWorkingDirectory: String?
    public var timeout: Int

    public init(
        id: UUID = UUID(),
        name: String,
        command: String,
        outputDir: String = "dist/builds",
        artifactPattern: String = "{NAME}-v{VERSION}-{DATE}",
        installedAppPath: String? = nil,
        versionFile: String = "VERSION",
        keepLatest: Int = 3,
        relativeWorkingDirectory: String? = nil,
        timeout: Int = 600
    ) {
        self.id = id
        self.name = name
        self.command = command
        self.outputDir = outputDir
        self.artifactPattern = artifactPattern
        self.installedAppPath = installedAppPath
        self.versionFile = versionFile
        self.keepLatest = keepLatest
        self.relativeWorkingDirectory = relativeWorkingDirectory
        self.timeout = timeout
    }

    private enum CodingKeys: String, CodingKey {
        case id, name, command, outputDir, artifactPattern
        case installedAppPath, versionFile, keepLatest, relativeWorkingDirectory, timeout
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decodeIfPresent(UUID.self, forKey: .id) ?? UUID()
        name = try container.decode(String.self, forKey: .name)
        command = try container.decode(String.self, forKey: .command)
        outputDir = try container.decodeIfPresent(String.self, forKey: .outputDir) ?? "dist/builds"
        artifactPattern = try container.decodeIfPresent(String.self, forKey: .artifactPattern)
            ?? "{NAME}-v{VERSION}-{DATE}"
        installedAppPath = try container.decodeIfPresent(String.self, forKey: .installedAppPath)
        versionFile = try container.decodeIfPresent(String.self, forKey: .versionFile) ?? "VERSION"
        keepLatest = try container.decodeIfPresent(Int.self, forKey: .keepLatest) ?? 3
        relativeWorkingDirectory = try container.decodeIfPresent(String.self, forKey: .relativeWorkingDirectory)
        timeout = try container.decodeIfPresent(Int.self, forKey: .timeout) ?? 600
    }
}

public struct ManifestSetupStep: Codable, Equatable, Sendable {
    static let fields: Set<String> = [
        "id", "name", "check", "install", "openApp", "workingDirectory", "timeout"
    ]

    public let id: UUID?
    public let name: String
    public let check: String
    public let install: String?
    public let openApp: String?
    public let workingDirectory: String?
    public let timeout: Int?

    init(_ step: SetupStep) {
        id = step.id
        name = step.name
        check = step.check
        install = step.install
        openApp = step.openApp
        workingDirectory = step.relativeWorkingDirectory
        timeout = step.timeout
    }

    func step(existing: SetupStep?) -> SetupStep {
        SetupStep(
            id: existing?.id ?? id ?? UUID(),
            name: name.trimmingCharacters(in: .whitespacesAndNewlines),
            check: check,
            install: install,
            openApp: openApp,
            relativeWorkingDirectory: workingDirectory,
            timeout: timeout ?? 300
        )
    }

    func validate(_ step: SetupStep, root: URL) throws {
        guard !step.name.isEmpty,
              !step.check.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
              (step.install?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty == false)
                || (step.openApp?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty == false),
              (1...1800).contains(step.timeout) else {
            throw ManifestError.invalidFile
        }
        let path = step.relativeWorkingDirectory ?? ""
        guard !path.hasPrefix("/"), !path.utf8.contains(0),
              (try? LaunchConfiguration.workingDirectory(root: root, relative: path)) != nil else {
            throw ManifestError.invalidFile
        }
    }
}

public struct ManifestBuildRule: Codable, Equatable, Sendable {
    static let fields: Set<String> = [
        "id", "name", "command", "outputDir", "artifactPattern",
        "installedAppPath", "versionFile", "keepLatest", "workingDirectory", "timeout"
    ]

    public let id: UUID?
    public let name: String
    public let command: String
    public let outputDir: String?
    public let artifactPattern: String?
    public let installedAppPath: String?
    public let versionFile: String?
    public let keepLatest: Int?
    public let workingDirectory: String?
    public let timeout: Int?

    init(_ rule: BuildRule) {
        id = rule.id
        name = rule.name
        command = rule.command
        outputDir = rule.outputDir
        artifactPattern = rule.artifactPattern
        installedAppPath = rule.installedAppPath
        versionFile = rule.versionFile
        keepLatest = rule.keepLatest
        workingDirectory = rule.relativeWorkingDirectory
        timeout = rule.timeout
    }

    func rule(existing: BuildRule?) -> BuildRule {
        BuildRule(
            id: existing?.id ?? id ?? UUID(),
            name: name.trimmingCharacters(in: .whitespacesAndNewlines),
            command: command,
            outputDir: outputDir ?? "dist/builds",
            artifactPattern: artifactPattern ?? "{NAME}-v{VERSION}-{DATE}",
            installedAppPath: installedAppPath,
            versionFile: versionFile ?? "VERSION",
            keepLatest: keepLatest ?? 3,
            relativeWorkingDirectory: workingDirectory,
            timeout: timeout ?? 600
        )
    }

    func validate(_ rule: BuildRule, root: URL) throws {
        guard !rule.name.isEmpty,
              !rule.command.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
              !rule.outputDir.isEmpty, !rule.outputDir.hasPrefix("/"),
              !rule.outputDir.split(separator: "/").contains(".."),
              !rule.versionFile.isEmpty, !rule.versionFile.hasPrefix("/"),
              !rule.versionFile.split(separator: "/").contains(".."),
              (1...50).contains(rule.keepLatest),
              (1...3600).contains(rule.timeout) else {
            throw ManifestError.invalidFile
        }
        let path = rule.relativeWorkingDirectory ?? ""
        guard !path.hasPrefix("/"), !path.utf8.contains(0),
              (try? LaunchConfiguration.workingDirectory(root: root, relative: path)) != nil else {
            throw ManifestError.invalidFile
        }
    }
}
