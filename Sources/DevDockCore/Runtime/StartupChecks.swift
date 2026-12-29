import Foundation
import Synchronization

extension ServiceRule {
    public func browserURL(for snapshot: ServiceSnapshot) -> URL? {
        guard case .running(_, let port) = snapshot.state, port == snapshot.requestedPort else { return nil }
        if let port, !snapshot.listeners.contains(where: { $0.port == port }) { return nil }
        if browserTemplate == nil && readinessPath == nil,
           let port, WebInterfaceHeuristic.isNonWebService(port: port, command: command) {
            return nil
        }
        return resolvedURL(port: port)
    }

    private func resolvedURL(port: Int?) -> URL? {
        let template = browserTemplate ?? "http://localhost:{PORT}"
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

struct StartupChecks {
    private let path: String?
    private var marker: String?
    private var probe: LocalProbe?

    init(rule: ServiceRule) {
        path = rule.readinessPath
        marker = rule.readinessLog
    }

    mutating func ready(output: String, port: Int?) -> Bool {
        if let marker, !output.contains(marker) { return false }
        marker = nil
        guard let path else { return true }
        guard let port, let url = URL(string: "http://127.0.0.1:\(port)" + path) else { return false }
        if let probe, probe.result == nil { return false }
        if probe?.result == true { return true }
        probe = LocalProbe(url)
        return false
    }

    func cancel() { probe?.task.cancel() }
}

private final class LocalProbe: Sendable {
    private let status = ProbeStatus()
    let task: Task<Void, Never>
    var result: Bool? { status.value.withLock { $0 } }

    init(_ url: URL) {
        let response = ProbeResponse()
        task = Task { [status] in
            let configuration = URLSessionConfiguration.ephemeral
            configuration.timeoutIntervalForResource = 2
            configuration.httpCookieStorage = nil
            configuration.urlCredentialStorage = nil
            configuration.urlCache = nil
            let session = URLSession(configuration: configuration, delegate: response, delegateQueue: nil)
            defer { session.invalidateAndCancel() }
            let result = try? await session.bytes(from: url).1
            let code = (result as? HTTPURLResponse)?.statusCode ?? 0
            status.value.withLock { $0 = (200..<300).contains(code) }
        }
    }
}

private final class ProbeResponse: NSObject, URLSessionTaskDelegate {
    func urlSession(_ session: URLSession, task: URLSessionTask,
                    willPerformHTTPRedirection response: HTTPURLResponse,
                    newRequest request: URLRequest) async -> URLRequest? { nil }
}

private final class ProbeStatus: Sendable {
    let value = Mutex<Bool?>(nil)
}

public enum WebInterfaceHeuristic {
    private static let nonWebPorts: Set<Int> = [
        22, 25, 53, 389, 636, 1433, 1521, 2379, 2380,
        3306, 4222, 5432, 5672, 6379, 9042, 9092, 11211, 27017
    ]

    private static let nonWebCommands: [String] = [
        "postgres", "mysqld", "mariadbd", "redis-server", "valkey-server",
        "mongod", "memcached", "rabbitmq", "kafka", "nats-server", "etcd"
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
}
