import Foundation

/// Tek bir projenin yerel geliştirme yapılandırması.
public struct ProjectDefinition: Identifiable, Codable, Hashable, Sendable {
    public let id: UUID
    public var name: String
    public var rootPath: String
    public var services: [ServiceRule]
    public var tags: [String]

    public init(
        id: UUID = UUID(),
        name: String,
        rootPath: String,
        services: [ServiceRule] = [],
        tags: [String] = []
    ) {
        self.id = id
        self.name = name
        self.rootPath = rootPath
        self.services = services
        self.tags = tags
    }

    private enum CodingKeys: String, CodingKey {
        case id, name, rootPath, services, tags
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.id = try container.decodeIfPresent(UUID.self, forKey: .id) ?? UUID()
        self.name = try container.decode(String.self, forKey: .name)
        self.rootPath = try container.decode(String.self, forKey: .rootPath)
        self.services = try container.decodeIfPresent([ServiceRule].self, forKey: .services) ?? []
        self.tags = try container.decodeIfPresent([String].self, forKey: .tags) ?? []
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

    public init(
        id: UUID = UUID(),
        name: String,
        command: String,
        relativeWorkingDirectory: String? = nil,
        defaultPort: Int? = nil,
        portOverride: Int? = nil,
        portEnvVar: String = "PORT",
        environment: [String: String] = [:],
        autoOpenURL: Bool = false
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
    }
}

/// Bir servisin anlık çalışma durumu.
public enum ServiceRuntimeState: Equatable, Sendable {
    case stopped
    case starting
    case running(pid: Int32, port: Int?)
    case failed(exitCode: Int32)

    public var isActive: Bool {
        switch self {
        case .starting, .running:
            return true
        case .stopped, .failed:
            return false
        }
    }
}
