import Foundation
import Synchronization

/// Bir yerel TCP portunun konuştuğu protokol.
public enum EndpointScheme: String, Equatable, Sendable {
    case http
    case https
    case tcp
}

/// Çalışan servisin HTTP/HTTPS sağlık durumu.
public enum ServiceHealth: Equatable, Sendable {
    case unknown
    case healthy
    case degraded(Int)
}

/// Yalnız loopback (`127.0.0.1` / `localhost`) üzerinde kısa zaman aşımlı protokol ve sağlık yoklaması yapar.
public enum LoopbackEndpointProbe {
    public static func detectScheme(port: Int) async -> EndpointScheme {
        guard (1...65535).contains(port) else { return .tcp }
        if await probeHTTPStatus(scheme: "http", port: port, path: "/") != nil {
            return .http
        }
        if await probeHTTPStatus(scheme: "https", port: port, path: "/") != nil {
            return .https
        }
        return .tcp
    }

    public static func checkHealth(port: Int, path: String, preferHTTPS: Bool) async -> ServiceHealth {
        guard (1...65535).contains(port) else { return .unknown }
        let order = preferHTTPS ? ["https", "http"] : ["http", "https"]
        for scheme in order {
            if let code = await probeHTTPStatus(scheme: scheme, port: port, path: path) {
                return (200..<300).contains(code) ? .healthy : .degraded(code)
            }
        }
        return .unknown
    }

    static func probeHTTPStatus(scheme: String, port: Int, path: String) async -> Int? {
        guard let url = URL(string: "\(scheme)://127.0.0.1:\(port)" + path) else { return nil }
        let configuration = URLSessionConfiguration.ephemeral
        configuration.timeoutIntervalForRequest = 1.2
        configuration.timeoutIntervalForResource = 1.8
        configuration.httpCookieStorage = nil
        configuration.urlCredentialStorage = nil
        configuration.urlCache = nil
        let delegate = LoopbackSessionDelegate()
        let session = URLSession(configuration: configuration, delegate: delegate, delegateQueue: nil)
        defer { session.invalidateAndCancel() }
        var request = URLRequest(url: url)
        request.httpMethod = "GET"
        guard let (_, response) = try? await session.bytes(for: request),
              let http = response as? HTTPURLResponse else {
            return nil
        }
        return http.statusCode
    }
}

/// Yalnız yerel loopback (`127.0.0.1`, `localhost`, `::1`) self-signed sertifikalarını kabul eder;
/// yönlendirmeleri takip etmez.
final class LoopbackSessionDelegate: NSObject, URLSessionTaskDelegate {
    private static let allowedHosts: Set<String> = ["127.0.0.1", "localhost", "::1"]

    func urlSession(
        _ session: URLSession,
        task: URLSessionTask,
        willPerformHTTPRedirection response: HTTPURLResponse,
        newRequest request: URLRequest
    ) async -> URLRequest? {
        nil
    }

    func urlSession(
        _ session: URLSession,
        didReceive challenge: URLAuthenticationChallenge
    ) async -> (URLSession.AuthChallengeDisposition, URLCredential?) {
        let host = challenge.protectionSpace.host.lowercased()
        guard challenge.protectionSpace.authenticationMethod == NSURLAuthenticationMethodServerTrust,
              Self.allowedHosts.contains(host),
              let trust = challenge.protectionSpace.serverTrust else {
            return (.performDefaultHandling, nil)
        }
        return (.useCredential, URLCredential(trust: trust))
    }
}

private final class ProbeBox<Value: Sendable>: Sendable {
    let value = Mutex<Value?>(nil)
}

final class SchemeProbe: Sendable {
    private let box = ProbeBox<EndpointScheme>()
    let task: Task<Void, Never>
    var result: EndpointScheme? { box.value.withLock { $0 } }

    init(port: Int) {
        let box = self.box
        task = Task {
            let detected = await LoopbackEndpointProbe.detectScheme(port: port)
            box.value.withLock { $0 = detected }
        }
    }
}

final class HealthProbe: Sendable {
    private let box = ProbeBox<ServiceHealth>()
    let task: Task<Void, Never>
    var result: ServiceHealth? { box.value.withLock { $0 } }

    init(port: Int, path: String, preferHTTPS: Bool) {
        let box = self.box
        task = Task {
            let checked = await LoopbackEndpointProbe.checkHealth(
                port: port, path: path, preferHTTPS: preferHTTPS
            )
            box.value.withLock { $0 = checked }
        }
    }
}
