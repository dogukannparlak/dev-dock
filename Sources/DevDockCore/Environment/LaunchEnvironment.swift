import Foundation

public struct LaunchEnvironment: Sendable {
    public enum Source: Equatable, Sendable {
        case inherited
        case file(String)
        case service
        case port
    }

    public struct Entry: Identifiable, Sendable {
        public var id: String { key }
        public let key: String
        public let value: String
        public let source: Source
    }

    public let entries: [Entry]
    let redactedValues: Set<String>

    var variables: [String: String] {
        Dictionary(uniqueKeysWithValues: entries.map { ($0.key, $0.value) })
    }

    static func resolve(
        root: URL, directory: URL, rule: ServiceRule, port: Int?, inherited: [String: String]
    ) throws -> Self {
        var entries = inherited.mapValues { ($0, Source.inherited) }
        var valuesToMask: Set<String> = []
        if rule.loadEnvironmentFiles {
            var visited: Set<URL> = []
            for folder in [root, directory] {
                for name in [".env", ".env.local"] {
                    let file = folder.appendingPathComponent(name).resolvingSymlinksInPath()
                    guard visited.insert(file).inserted else { continue }
                    let variables = try read(file)
                    valuesToMask.formUnion(variables.values.filter { !$0.isEmpty })
                    entries.merge(variables.mapValues { ($0, .file(file.path)) }) { _, newer in newer }
                }
            }
        }
        for (key, value) in rule.environment {
            guard DotEnv.isValidKey(key), !value.utf8.contains(0) else {
                throw LaunchError.invalidEnvironment
            }
            entries[key] = (value, .service)
        }
        if rule.injectPort, let port {
            guard DotEnv.isValidKey(rule.portEnvVar) else { throw LaunchError.invalidEnvironment }
            entries[rule.portEnvVar] = (String(port), .port)
        }
        return Self(
            entries: entries.map { Entry(key: $0.key, value: $0.value.0, source: $0.value.1) }
                .sorted { $0.key < $1.key },
            redactedValues: valuesToMask
        )
    }

    private static func read(_ file: URL) throws -> [String: String] {
        do {
            guard try file.resourceValues(forKeys: [.isRegularFileKey]).isRegularFile == true else {
                throw LaunchError.invalidEnvFile(path: file.path, line: nil)
            }
            return try DotEnv.parse(String(contentsOf: file, encoding: .utf8))
        } catch let error as DotEnv.InvalidLine {
            throw LaunchError.invalidEnvFile(path: file.path, line: error.line)
        } catch let error as NSError
            where error.domain == NSCocoaErrorDomain
                && [NSFileNoSuchFileError, NSFileReadNoSuchFileError].contains(error.code) {
            return [:]
        } catch {
            throw LaunchError.invalidEnvFile(path: file.path, line: nil)
        }
    }
}
