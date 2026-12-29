import Foundation

/// Ham konsol çıktısındaki yaygın kök nedenleri kısa, anlaşılır tanıya çevirir.
public enum OutputDiagnostic: Equatable, Sendable {
    case dockerDaemonUnavailable
    case connectionRefused(String?)
    case addressInUse
    case missingDependency
    case missingDatabaseExtension(String)

    public static func detect(in output: String) -> OutputDiagnostic? {
        guard !output.isEmpty else { return nil }
        let tail = String(output.suffix(4096))
        let lower = tail.lowercased()

        if lower.contains("docker.sock")
            || lower.contains("cannot connect to the docker daemon")
            || lower.contains("failed to connect to the docker api")
            || lower.contains("is the docker daemon running") {
            return .dockerDaemonUnavailable
        }
        if lower.contains("$libdir/vector") || lower.contains("extension \"vector\" is not available") {
            return .missingDatabaseExtension("pgvector")
        }
        if lower.contains("eaddrinuse") || lower.contains("address already in use") {
            return .addressInUse
        }
        if lower.contains("connection refused") || lower.contains("econnrefused") {
            return .connectionRefused(extractEndpoint(from: tail))
        }
        if lower.contains("modulenotfounderror")
            || lower.contains("no module named")
            || lower.contains("cannot find module")
            || lower.contains("command not found") {
            return .missingDependency
        }
        return nil
    }

    private static func extractEndpoint(from text: String) -> String? {
        if let match = text.firstMatch(of: /(?:127\.0\.0\.1|localhost):([0-9]{2,5})/) {
            return "localhost:\(match.1)"
        }
        if let match = text.firstMatch(of: /port\s+([0-9]{2,5})\s+failed/) {
            return ":\(match.1)"
        }
        return nil
    }
}
