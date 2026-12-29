import Foundation

/// Proje notu: tek bir düz metin veya dil koduna göre (`tr`, `en` vb.) sözlük olarak saklanır.
public struct LocalizedNote: Codable, Hashable, Sendable {
    public var plain: String?
    public var translations: [String: String]

    public init(_ plain: String) {
        let trimmed = plain.trimmingCharacters(in: .whitespacesAndNewlines)
        self.plain = trimmed.isEmpty ? nil : trimmed
        self.translations = [:]
    }

    public init(translations: [String: String]) {
        self.plain = nil
        var cleaned: [String: String] = [:]
        for (key, value) in translations {
            let lang = key.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
            let text = value.trimmingCharacters(in: .whitespacesAndNewlines)
            if !lang.isEmpty, !text.isEmpty { cleaned[lang] = text }
        }
        self.translations = cleaned
    }

    public var isEmpty: Bool {
        (plain?.isEmpty ?? true) && translations.isEmpty
    }

    public var allValues: [String] {
        if let plain { return [plain] }
        return Array(translations.values)
    }

    public func text(for languageCode: String) -> String? {
        if let plain, !plain.isEmpty { return plain }
        let code = languageCode.lowercased()
        if let exact = translations[code], !exact.isEmpty { return exact }
        if let prefix = code.split(separator: "-").first.map(String.init),
           let short = translations[prefix], !short.isEmpty {
            return short
        }
        if let english = translations["en"], !english.isEmpty { return english }
        if let turkish = translations["tr"], !turkish.isEmpty { return turkish }
        return translations.sorted { $0.key < $1.key }.first?.value
    }

    public init(from decoder: Decoder) throws {
        let single = try decoder.singleValueContainer()
        if let text = try? single.decode(String.self) {
            self.init(text)
            return
        }
        let map = try single.decode([String: String].self)
        self.init(translations: map)
    }

    public func encode(to encoder: Encoder) throws {
        var single = encoder.singleValueContainer()
        if let plain {
            try single.encode(plain)
        } else {
            try single.encode(translations)
        }
    }
}

/// Tek bir projenin yerel geliştirme yapılandırması.
public struct ProjectDefinition: Identifiable, Codable, Hashable, Sendable {
    public let id: UUID
    public var name: String
    public var rootPath: String
    public var services: [ServiceRule]
    public var tags: [String]
    public var notes: LocalizedNote?
    public var setup: [SetupStep]
    public var builds: [BuildRule]

    public init(
        id: UUID = UUID(),
        name: String,
        rootPath: String,
        services: [ServiceRule] = [],
        tags: [String] = [],
        notes: LocalizedNote? = nil,
        setup: [SetupStep] = [],
        builds: [BuildRule] = []
    ) {
        self.id = id
        self.name = name
        self.rootPath = rootPath
        self.services = services
        self.tags = tags
        self.notes = notes
        self.setup = setup
        self.builds = builds
    }

    private enum CodingKeys: String, CodingKey {
        case id, name, rootPath, services, tags, notes, setup, builds
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.id = try container.decodeIfPresent(UUID.self, forKey: .id) ?? UUID()
        self.name = try container.decode(String.self, forKey: .name)
        self.rootPath = try container.decode(String.self, forKey: .rootPath)
        self.services = try container.decodeIfPresent([ServiceRule].self, forKey: .services) ?? []
        self.tags = try container.decodeIfPresent([String].self, forKey: .tags) ?? []
        let decodedNotes = try container.decodeIfPresent(LocalizedNote.self, forKey: .notes)
        self.notes = decodedNotes?.isEmpty == true ? nil : decodedNotes
        self.setup = try container.decodeIfPresent([SetupStep].self, forKey: .setup) ?? []
        self.builds = try container.decodeIfPresent([BuildRule].self, forKey: .builds) ?? []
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
