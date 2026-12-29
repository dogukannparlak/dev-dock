import Foundation

public struct ToolRunResult: Equatable, Sendable {
    public let exitCode: Int32
    public let output: String
    public var succeeded: Bool { exitCode == 0 }

    public init(exitCode: Int32, output: String) {
        self.exitCode = exitCode
        self.output = output
    }
}

public struct SetupCheckResult: Identifiable, Equatable, Sendable {
    public var id: UUID { step.id }
    public let step: SetupStep
    public let satisfied: Bool
}

public struct BuildArtifact: Identifiable, Equatable, Sendable {
    public var id: String { url.path }
    public let url: URL
    public let name: String
    public let bytes: Int64
    public let modifiedAt: Date
}

public struct BuildStatus: Equatable, Sendable {
    public let repoVersion: String?
    public let gitSHA: String?
    public let gitDirty: Bool
    public let installedVersion: String?
    public let installedExists: Bool
    public let artifacts: [BuildArtifact]
    public let keepLatest: Int

    public var staleArtifacts: [BuildArtifact] {
        Array(artifacts.dropFirst(max(1, keepLatest)))
    }

    public var reclaimableBytes: Int64 {
        staleArtifacts.reduce(0) { $0 + $1.bytes }
    }

    public var needsRebuild: Bool {
        guard installedExists else { return true }
        if let repoVersion, let installedVersion, repoVersion != installedVersion { return true }
        return gitDirty
    }
}

public enum SetupRunner {
    public static func checkAll(project: ProjectDefinition) async -> [SetupCheckResult] {
        var results: [SetupCheckResult] = []
        for step in project.setup {
            let outcome = await runShell(
                command: step.check,
                project: project,
                relativeDirectory: step.relativeWorkingDirectory,
                extraEnv: [:]
            )
            results.append(SetupCheckResult(step: step, satisfied: outcome.succeeded))
        }
        return results
    }

    public static func install(step: SetupStep, project: ProjectDefinition) async -> ToolRunResult {
        guard let command = step.install, !command.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            return ToolRunResult(exitCode: 0, output: "")
        }
        return await runShell(
            command: command,
            project: project,
            relativeDirectory: step.relativeWorkingDirectory,
            extraEnv: [:]
        )
    }
}

public enum BuildManager {
    public static func status(for rule: BuildRule, project: ProjectDefinition) -> BuildStatus {
        let root = URL(fileURLWithPath: project.rootPath, isDirectory: true)
            .standardizedFileURL.resolvingSymlinksInPath()
        let versionURL = root.appendingPathComponent(rule.versionFile)
        let repoVersion = (try? String(contentsOf: versionURL, encoding: .utf8))?
            .trimmingCharacters(in: .whitespacesAndNewlines)
        let (sha, dirty) = readGitState(at: root)

        var installedExists = false
        var installedVersion: String?
        if let appPath = rule.installedAppPath, !appPath.isEmpty {
            let appURL = URL(fileURLWithPath: appPath)
            installedExists = FileManager.default.fileExists(atPath: appURL.path)
            if installedExists, let bundle = Bundle(url: appURL) {
                installedVersion = bundle.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String
            }
        }

        let outputURL = root.appendingPathComponent(rule.outputDir, isDirectory: true)
        let artifacts = listArtifacts(in: outputURL)
        return BuildStatus(
            repoVersion: repoVersion?.isEmpty == true ? nil : repoVersion,
            gitSHA: sha,
            gitDirty: dirty,
            installedVersion: installedVersion,
            installedExists: installedExists,
            artifacts: artifacts,
            keepLatest: rule.keepLatest
        )
    }

    public static func resolvedArtifactName(
        rule: BuildRule,
        project: ProjectDefinition,
        date: Date = Date()
    ) -> String {
        let current = status(for: rule, project: project)
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy-MM-dd"
        let safeName = project.name
            .replacingOccurrences(of: " ", with: "-")
            .replacingOccurrences(of: "/", with: "-")
        return rule.artifactPattern
            .replacingOccurrences(of: "{NAME}", with: safeName)
            .replacingOccurrences(of: "{VERSION}", with: current.repoVersion ?? "0.0.0")
            .replacingOccurrences(of: "{DATE}", with: formatter.string(from: date))
            .replacingOccurrences(of: "{SHA}", with: current.gitSHA ?? "local")
    }

    public static func runBuild(rule: BuildRule, project: ProjectDefinition) async -> ToolRunResult {
        let root = URL(fileURLWithPath: project.rootPath, isDirectory: true)
            .standardizedFileURL.resolvingSymlinksInPath()
        let outputURL = root.appendingPathComponent(rule.outputDir, isDirectory: true)
        try? FileManager.default.createDirectory(at: outputURL, withIntermediateDirectories: true)
        let current = status(for: rule, project: project)
        let artifactName = resolvedArtifactName(rule: rule, project: project)
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy-MM-dd"
        let env: [String: String] = [
            "DEVDOCK_VERSION": current.repoVersion ?? "0.0.0",
            "DEVDOCK_DATE": formatter.string(from: Date()),
            "DEVDOCK_SHA": current.gitSHA ?? "local",
            "DEVDOCK_ARTIFACT_NAME": artifactName,
            "DEVDOCK_OUTPUT_DIR": outputURL.path
        ]
        return await runShell(
            command: rule.command,
            project: project,
            relativeDirectory: rule.relativeWorkingDirectory,
            extraEnv: env
        )
    }

    @discardableResult
    public static func pruneOldArtifacts(rule: BuildRule, project: ProjectDefinition) throws -> [URL] {
        let root = URL(fileURLWithPath: project.rootPath, isDirectory: true)
            .standardizedFileURL.resolvingSymlinksInPath()
        let outputURL = root.appendingPathComponent(rule.outputDir, isDirectory: true)
            .standardizedFileURL.resolvingSymlinksInPath()
        guard outputURL.pathComponents.starts(with: root.pathComponents) else { return [] }
        let stale = status(for: rule, project: project).staleArtifacts
        var removed: [URL] = []
        for item in stale {
            let resolved = item.url.standardizedFileURL.resolvingSymlinksInPath()
            guard resolved.pathComponents.starts(with: outputURL.pathComponents) else { continue }
            try FileManager.default.removeItem(at: resolved)
            removed.append(resolved)
        }
        return removed
    }

    private static func listArtifacts(in folder: URL) -> [BuildArtifact] {
        guard let entries = try? FileManager.default.contentsOfDirectory(
            at: folder,
            includingPropertiesForKeys: [.contentModificationDateKey, .fileSizeKey, .isDirectoryKey],
            options: [.skipsHiddenFiles]
        ) else { return [] }
        let items: [BuildArtifact] = entries.compactMap { url in
            let values = try? url.resourceValues(forKeys: [.contentModificationDateKey, .fileSizeKey, .isDirectoryKey])
            let modified = values?.contentModificationDate ?? .distantPast
            let bytes = values?.isDirectory == true ? directorySize(url) : Int64(values?.fileSize ?? 0)
            return BuildArtifact(url: url, name: url.lastPathComponent, bytes: bytes, modifiedAt: modified)
        }
        return items.sorted { $0.modifiedAt > $1.modifiedAt }
    }

    private static func directorySize(_ folder: URL) -> Int64 {
        guard let enumerator = FileManager.default.enumerator(
            at: folder, includingPropertiesForKeys: [.fileSizeKey]
        ) else { return 0 }
        var total: Int64 = 0
        for case let fileURL as URL in enumerator {
            if let size = (try? fileURL.resourceValues(forKeys: [.fileSizeKey]))?.fileSize {
                total += Int64(size)
            }
        }
        return total
    }

    private static func readGitState(at root: URL) -> (String?, Bool) {
        let shaOut = runSync("/usr/bin/git", ["-C", root.path, "rev-parse", "--short", "HEAD"])
        let sha = shaOut.exitCode == 0 ? shaOut.output.trimmingCharacters(in: .whitespacesAndNewlines) : nil
        let statusOut = runSync("/usr/bin/git", ["-C", root.path, "status", "--porcelain"])
        let dirty = statusOut.exitCode == 0 && !statusOut.output.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        return (sha?.isEmpty == true ? nil : sha, dirty)
    }
}

private func runShell(
    command: String,
    project: ProjectDefinition,
    relativeDirectory: String?,
    extraEnv: [String: String]
) async -> ToolRunResult {
    await Task.detached(priority: .userInitiated) {
        let root = URL(fileURLWithPath: project.rootPath, isDirectory: true)
            .standardizedFileURL.resolvingSymlinksInPath()
        let directory = (try? LaunchConfiguration.workingDirectory(root: root, relative: relativeDirectory)) ?? root
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/bin/zsh")
        process.arguments = ["-lc", command]
        process.currentDirectoryURL = directory
        var env = ProcessInfo.processInfo.environment
        for (key, value) in extraEnv { env[key] = value }
        process.environment = env
        let pipe = Pipe()
        process.standardOutput = pipe
        process.standardError = pipe
        process.standardInput = FileHandle.nullDevice
        do {
            try process.run()
        } catch {
            return ToolRunResult(exitCode: 127, output: error.localizedDescription)
        }
        let data = pipe.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()
        let text = String(data: data, encoding: .utf8) ?? ""
        return ToolRunResult(exitCode: process.terminationStatus, output: text)
    }.value
}

private func runSync(_ executable: String, _ arguments: [String]) -> ToolRunResult {
    let process = Process()
    process.executableURL = URL(fileURLWithPath: executable)
    process.arguments = arguments
    let pipe = Pipe()
    process.standardOutput = pipe
    process.standardError = FileHandle.nullDevice
    process.standardInput = FileHandle.nullDevice
    do {
        try process.run()
    } catch {
        return ToolRunResult(exitCode: 127, output: "")
    }
    let data = pipe.fileHandleForReading.readDataToEndOfFile()
    process.waitUntilExit()
    return ToolRunResult(exitCode: process.terminationStatus, output: String(data: data, encoding: .utf8) ?? "")
}
