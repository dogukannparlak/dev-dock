import Foundation

/// Tek bir projenin yerel geliştirme yapılandırması.
public struct ProjectDefinition: Identifiable, Codable, Hashable, Sendable {
    public let id: UUID
    public var name: String
    public var rootPath: String
    public var services: [ServiceRule]
    public var tags: [String]
    public var notes: String?

    public init(
        id: UUID = UUID(),
        name: String,
        rootPath: String,
        services: [ServiceRule] = [],
        tags: [String] = [],
        notes: String? = nil
    ) {
        self.id = id
        self.name = name
        self.rootPath = rootPath
        self.services = services
        self.tags = tags
        self.notes = notes
    }

    private enum CodingKeys: String, CodingKey {
        case id, name, rootPath, services, tags, notes
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.id = try container.decodeIfPresent(UUID.self, forKey: .id) ?? UUID()
        self.name = try container.decode(String.self, forKey: .name)
        self.rootPath = try container.decode(String.self, forKey: .rootPath)
        self.services = try container.decodeIfPresent([ServiceRule].self, forKey: .services) ?? []
        self.tags = try container.decodeIfPresent([String].self, forKey: .tags) ?? []
        self.notes = try container.decodeIfPresent(String.self, forKey: .notes)
    }

    @discardableResult
    public mutating func rename(to newName: String) -> Bool {
        let trimmed = newName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, trimmed != name else { return false }
        name = trimmed
        return true
    }

    @discardableResult
    public mutating func removeService(id serviceID: UUID) -> Bool {
        let before = services.count
        services.removeAll { $0.id == serviceID }
        return services.count != before
    }

    @discardableResult
    public mutating func moveService(id serviceID: UUID, offset: Int) -> Bool {
        guard offset != 0,
              let index = services.firstIndex(where: { $0.id == serviceID }) else { return false }
        let target = index + offset
        guard services.indices.contains(target) else { return false }
        services.swapAt(index, target)
        return true
    }
}

/// Proje içindeki tek bir servisin (frontend, API, worker vb.) başlatma kuralı.
public struct ServiceRule: Identifiable, Codable, Hashable, Sendable {
    public let id: UUID
    public var name: String
    public var command: String
    public var relativeWorkingDirectory: String?
    public var defaultPort: Int?
    public var portOverride: Int?
    public var portEnvVar: String
    public var environment: [String: String]
    public var autoOpenURL: Bool
    public var kind: Kind
    public var injectPort: Bool
    public var loadEnvironmentFiles: Bool
    public var browserTemplate: String?
    public var readinessPath: String?
    public var readinessLog: String?
    public var interactive: Bool
    public var autoSelectNextFreePort: Bool
    public var startupTimeout: Int

    public enum Kind: String, Codable, CaseIterable, Sendable {
        case service
        case job
    }

    public var canOverridePort: Bool {
        kind == .service && (injectPort || command.contains("{PORT}"))
    }

    public init(
        id: UUID = UUID(),
        name: String,
        command: String,
        relativeWorkingDirectory: String? = nil,
        defaultPort: Int? = nil,
        portOverride: Int? = nil,
        portEnvVar: String = "PORT",
        environment: [String: String] = [:],
        autoOpenURL: Bool = false,
        kind: Kind = .service,
        injectPort: Bool = true,
        loadEnvironmentFiles: Bool = false,
        startupTimeout: Int = 30,
        browserTemplate: String? = nil,
        readinessPath: String? = nil,
        readinessLog: String? = nil,
        interactive: Bool = false,
        autoSelectNextFreePort: Bool = false
    ) {
        self.id = id
        self.name = name
        self.command = command
        self.relativeWorkingDirectory = relativeWorkingDirectory
        self.defaultPort = defaultPort
        self.portOverride = portOverride
        self.portEnvVar = portEnvVar
        self.environment = environment
        self.autoOpenURL = autoOpenURL
        self.kind = kind
        self.injectPort = injectPort
        self.loadEnvironmentFiles = loadEnvironmentFiles
        self.startupTimeout = startupTimeout
        self.browserTemplate = browserTemplate
        self.readinessPath = readinessPath
        self.readinessLog = readinessLog
        self.interactive = interactive
        self.autoSelectNextFreePort = autoSelectNextFreePort
    }

    /// Kullanılacak etkin port: özel port varsa onu, yoksa varsayılan portu döner.
    public var effectivePort: Int? {
        portOverride ?? defaultPort
    }

    /// Komut içindeki `{PORT}` yer tutucusunu etkin portla değiştirir.
    public func resolvedCommand() -> String {
        guard let port = effectivePort else { return command }
        return command.replacingOccurrences(of: "{PORT}", with: String(port))
    }

    private enum CodingKeys: String, CodingKey {
        case id, name, command, relativeWorkingDirectory
        case defaultPort, portOverride, portEnvVar, environment, autoOpenURL
        case browserTemplate, readinessPath, readinessLog, interactive, autoSelectNextFreePort
        case kind, injectPort, loadEnvironmentFiles, startupTimeout
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.id = try container.decodeIfPresent(UUID.self, forKey: .id) ?? UUID()
        self.name = try container.decode(String.self, forKey: .name)
        self.command = try container.decode(String.self, forKey: .command)
        self.relativeWorkingDirectory = try container.decodeIfPresent(String.self, forKey: .relativeWorkingDirectory)
        self.defaultPort = try container.decodeIfPresent(Int.self, forKey: .defaultPort)
        self.portOverride = try container.decodeIfPresent(Int.self, forKey: .portOverride)
        self.portEnvVar = try container.decodeIfPresent(String.self, forKey: .portEnvVar) ?? "PORT"
        self.environment = try container.decodeIfPresent([String: String].self, forKey: .environment) ?? [:]
        self.autoOpenURL = try container.decodeIfPresent(Bool.self, forKey: .autoOpenURL) ?? false
        self.kind = try container.decodeIfPresent(Kind.self, forKey: .kind) ?? .service
        self.injectPort = try container.decodeIfPresent(Bool.self, forKey: .injectPort) ?? true
        self.loadEnvironmentFiles = try container.decodeIfPresent(Bool.self, forKey: .loadEnvironmentFiles) ?? false
        browserTemplate = try container.decodeIfPresent(String.self, forKey: .browserTemplate)
        readinessPath = try container.decodeIfPresent(String.self, forKey: .readinessPath)
        readinessLog = try container.decodeIfPresent(String.self, forKey: .readinessLog)
        interactive = try container.decodeIfPresent(Bool.self, forKey: .interactive) ?? false
        autoSelectNextFreePort = try container.decodeIfPresent(Bool.self, forKey: .autoSelectNextFreePort) ?? false
        self.startupTimeout = try container.decodeIfPresent(Int.self, forKey: .startupTimeout) ?? 30
    }
}
