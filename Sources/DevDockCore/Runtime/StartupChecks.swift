import Foundation
import Synchronization

extension ServiceRule {
    public func browserURL(for snapshot: ServiceSnapshot) -> URL? {
        guard case .running(_, let port) = snapshot.state, port == snapshot.requestedPort else { return nil }
        if let port, !snapshot.listeners.contains(where: { $0.port == port }) { return nil }
        if browserTemplate != nil {
            return resolvedURL(port: port, schemeOverride: nil)
        }
        if snapshot.detectedScheme == .tcp {
            return nil
        }
        if readinessPath == nil, let port, WebInterfaceHeuristic.isNonWebService(port: port, command: command) {
            return nil
        }
        let scheme: String? = snapshot.detectedScheme == .https ? "https" : nil
        return resolvedURL(port: port, schemeOverride: scheme)
    }

    private func resolvedURL(port: Int?, schemeOverride: String? = nil) -> URL? {
        let defaultTemplate = "\(schemeOverride ?? "http")://localhost:{PORT}"
        let template = browserTemplate ?? defaultTemplate
        guard port != nil || !template.contains("{PORT}") else { return nil }
        let text = template.replacingOccurrences(of: "{PORT}", with: port.map(String.init) ?? "")
        guard let url = URL(string: text, encodingInvalidCharacters: false),
              ["http", "https"].contains(url.scheme?.lowercased()),
              url.host?.isEmpty == false, url.user == nil, url.password == nil,
              url.port.map({ (1...65535).contains($0) }) ?? true else { return nil }
        return url
    }

    func validChecks(port: Int?) -> Bool {
        if browserTemplate != nil && resolvedURL(port: port) == nil { return false }
        if let path = readinessPath {
            guard kind == .service, port != nil, path.hasPrefix("/"), !path.hasPrefix("//"),
                  !path.contains("#"), URL(string: "http://127.0.0.1" + path,
                                           encodingInvalidCharacters: false) != nil else { return false }
        }
        if let readinessLog {
            return kind == .service && !readinessLog.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        }
        return true
    }
}

enum ReadinessResult: Equatable {
    case waiting
    case ready(ServiceHealth)
}

struct StartupChecks {
    let path: String?
    let preferHTTPS: Bool
    private var marker: String?
    private var probe: LocalProbe?
    private var nextProbeAt: ContinuousClock.Instant?

    init(rule: ServiceRule) {
        path = rule.readinessPath
        preferHTTPS = rule.browserTemplate?.lowercased().hasPrefix("https://") == true
        marker = rule.readinessLog
    }

    mutating func ready(output: String, port: Int?, now: ContinuousClock.Instant) -> ReadinessResult {
        if let marker, !output.contains(marker) { return .waiting }
        marker = nil
        guard let path else { return .ready(.unknown) }
        guard let port else { return .waiting }
        if let probe {
            guard let result = probe.result else { return .waiting }
            switch result {
            case .healthy:
                return .ready(.healthy)
            case .degraded(let code):
                // Sunucu HTTP/HTTPS yanıtı veriyor (ör. 503 degraded DB yok);
                // arayüz erişilebilir olduğundan servisi çalışıyor + Sorunlu olarak işaretle.
                return .ready(.degraded(code))
            case .unknown:
                self.probe = nil
                nextProbeAt = now.advanced(by: .seconds(1))
                return .waiting
            }
        }
        if let nextProbeAt, now < nextProbeAt { return .waiting }
        probe = LocalProbe(port: port, path: path, preferHTTPS: preferHTTPS)
        return .waiting
    }

    func cancel() { probe?.task.cancel() }
}

private final class LocalProbe: Sendable {
    private let status = ProbeStatus()
    let task: Task<Void, Never>
    var result: ServiceHealth? { status.value.withLock { $0 } }

    init(port: Int, path: String, preferHTTPS: Bool) {
        task = Task { [status] in
            let health = await LoopbackEndpointProbe.checkHealth(
                port: port, path: path, preferHTTPS: preferHTTPS
            )
            status.value.withLock { $0 = health }
        }
    }
}

private final class ProbeStatus: Sendable {
    let value = Mutex<ServiceHealth?>(nil)
}

public enum WebInterfaceHeuristic {
    private static let nonWebPorts: Set<Int> = [
        22, 25, 53, 389, 636, 1433, 1521, 2379, 2380,
        3306, 4222, 5432, 5672, 6379, 9042, 9092, 11211, 27017
    ]

    private static let nonWebCommands: [String] = [
        "postgres", "mysqld", "mariadbd", "redis-server", "valkey-server",
        "mongod", "memcached", "rabbitmq", "kafka", "nats-server", "etcd",
        "controlcenter", "rapportd", "sharingd", "airplayxpchelper",
        "mdnsresponder", "launchd", "airportd", "identityservicesd"
    ]

    private static let webCommands: Set<String> = [
        "node", "bun", "deno", "vite", "next", "nuxt", "python", "python3",
        "uvicorn", "gunicorn", "ruby", "rails", "php", "go", "caddy",
        "nginx", "httpd", "hugo", "astro", "jekyll", "swift", "java",
        "dotnet", "beam.smp", "esbuild", "webpack", "parcel"
    ]

    public static func isNonWebService(port: Int, command: String) -> Bool {
        if nonWebPorts.contains(port) { return true }
        let lowered = command.lowercased()
        return nonWebCommands.contains { lowered.contains($0) }
    }

    public static func probableWebURL(port: Int, command: String, framework: String? = nil) -> URL? {
        guard (1...65535).contains(port), !isNonWebService(port: port, command: command) else { return nil }
        let lowered = command.lowercased()
        let matchesCommand = webCommands.contains(lowered) || framework != nil
        let matchesPort = port == 80 || port == 443
            || (3000...3999).contains(port)
            || (4000...4999).contains(port)
            || (5000...5999).contains(port)
            || (8000...8999).contains(port)
            || (9000...9099).contains(port)
        guard matchesCommand || matchesPort else { return nil }
        let scheme = port == 443 ? "https" : "http"
        let suffix = (port == 80 || port == 443) ? "" : ":\(port)"
        return URL(string: "\(scheme)://localhost\(suffix)")
    }
}

extension PortListener {
    public func probableWebURL(reading: ProcessReading? = nil) -> URL? {
        WebInterfaceHeuristic.probableWebURL(port: port, command: command, framework: reading?.framework)
    }

    public func appBundleURL() -> URL? {
        guard let path = executablePath, let range = path.range(of: ".app/") else { return nil }
        let bundlePath = String(path[..<range.upperBound].dropLast())
        guard bundlePath.hasPrefix("/Applications/") || bundlePath.contains("/Applications/") else { return nil }
        return URL(fileURLWithPath: bundlePath)
    }
}
