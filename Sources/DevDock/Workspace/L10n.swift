import DevDockCore
import Foundation

enum AppLanguage: String, CaseIterable, Identifiable {
    case system
    case turkish = "tr"
    case english = "en"

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .system: return L10n.text("System")
        case .turkish: return "Türkçe"
        case .english: return "English"
        }
    }
}

enum L10n {
    static let preferenceKey = "appLanguage"

    static var selection: AppLanguage {
        let raw = UserDefaults.standard.string(forKey: preferenceKey) ?? AppLanguage.system.rawValue
        return AppLanguage(rawValue: raw) ?? .system
    }

    static var activeLanguageCode: String {
        switch selection {
        case .turkish: return "tr"
        case .english: return "en"
        case .system:
            return Locale.preferredLanguages.first?.lowercased().hasPrefix("tr") == true ? "tr" : "en"
        }
    }

    private static var activeBundle: Bundle {
        if let path = Bundle.module.path(forResource: activeLanguageCode, ofType: "lproj"),
           let localized = Bundle(path: path) {
            return localized
        }
        return Bundle.module
    }

    static func text(_ key: String) -> String {
        activeBundle.localizedString(forKey: key, value: key, table: nil)
    }

    static func status(_ state: ServiceRuntimeState) -> String {
        switch state {
        case .stopped: text("Stopped")
        case .starting: text("Starting")
        case .running: text("Running")
        case .stopping: text("Stopping")
        case .completed: text("Completed")
        case .blocked: text("Blocked")
        case .failed(let code): "\(text("Failed")) (\(code))"
        }
    }

    static func error(_ error: Error) -> String {
        if case WorkspaceFailure.serviceExited(let name, let state) = error {
            return "\(name) · \(status(state))"
        }
        guard let launchError = error as? LaunchError else { return text("The operation could not be completed.") }
        return configurationError(launchError) ?? runtimeError(launchError)
    }

    private static func configurationError(_ error: LaunchError) -> String? {
        switch error {
        case .invalidChecks: return text("Check the browser URL, HTTP path and log condition.")
        case .invalidCommand: return text("Enter a valid command.")
        case .invalidWorkingDirectory: return text("Choose a working directory inside the project.")
        case .invalidPort: return text("Use a TCP port from 1 to 65535 for a long-running service.")
        case .missingPort: return text("The command uses {PORT}. Set a port first.")
        case .portOverrideUnavailable: return text("Enable port injection or use {PORT} to change the port.")
        case .invalidEnvironment: return text("An environment variable name or value is invalid.")
        case .invalidEnvFile(let path, let line):
            let location = line.map { "\(path):\($0)" } ?? path
            return "\(text("Could not load environment file")) · \(location)"
        default: return nil
        }
    }

    private static func runtimeError(_ error: LaunchError) -> String {
        switch error {
        case .portOccupied(let conflict): return "\(text("TCP port in use")) · \(conflict.port)"
        case .portInspectionFailed: return text("Port availability could not be verified.")
        case .noFreePort: return text("No free port was found in the next 100 ports.")
        case .processChanged: return text("The port holder changed or cannot be verified. Check the port again.")
        case .processStopFailed: return text("Process shutdown could not be verified.")
        case .spawnFailed(let code): return "\(text("Could not start the command")) (\(code))"
        case .exitedBeforeReady: return text("The process exited before opening its configured port.")
        case .startupTimedOut: return text("The service exceeded its startup timeout.")
        default: return text("The operation could not be completed.")
        }
    }
}
