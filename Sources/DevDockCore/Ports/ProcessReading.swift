import Darwin
import Foundation

public struct ProcessReading: Sendable {
    public let uptime: Int
    public let cpuPercent: Double?
    public let residentBytes: UInt64?
    public let directory: String?
    public let project: String?
    public let framework: String?
    public let origin: String?

    static func match(_ directory: String?, command: String, projects: [ProjectDefinition]) -> String? {
        guard let directory, !command.isEmpty else { return nil }
        let matches = projects.filter {
            directory == $0.rootPath || directory.hasPrefix($0.rootPath + "/")
        }
        guard matches.count == 1, let project = matches.first else { return nil }
        if directory == project.rootPath { return project.name }
        let name = command.lowercased()
        return project.services.contains { rule in
            let words = rule.command.lowercased().split { $0.isWhitespace || $0 == "/" }
            return words.contains { $0 == name }
                || (name == "node" && words.contains { ["npm", "pnpm", "yarn"].contains(String($0)) })
        } ? project.name : nil
    }
}

struct ProcessSampler {
    private struct Sample {
        let identity: ProcessIdentity
        let time: UInt64
        let ticks: UInt64
    }

    private var previous = [Int32: Sample]()

    mutating func sample(_ pids: Set<Int32>, projects: [ProjectDefinition]) -> [Int32: ProcessReading] {
        var readings = [Int32: ProcessReading]()
        previous = previous.filter { pids.contains($0.key) }
        for pid in pids {
            guard let identity = ProcessIdentity.read(pid) else { continue }
            var task = proc_taskinfo()
            let size = Int32(MemoryLayout<proc_taskinfo>.size)
            let known = proc_pidinfo(pid, PROC_PIDTASKINFO, 0, &task, size) == size
            let current = Sample(identity: identity, time: mach_absolute_time(),
                                 ticks: task.pti_total_user + task.pti_total_system)
            var percent: Double?
            if known, let old = previous[pid], old.identity == identity,
               old.time < current.time, old.ticks <= current.ticks {
                percent = 100 * Double(current.ticks - old.ticks) / Double(current.time - old.time)
            }
            previous[pid] = known ? current : nil
            let cwd = directory(pid)
            let name = identity.path.isEmpty ? "" : URL(fileURLWithPath: identity.path).lastPathComponent
            let project = ProcessReading.match(cwd, command: name, projects: projects)
            let stack = attribution(identity)
            let framework = project.flatMap { _ in detectFramework(in: cwd, runtime: stack.framework) }
            readings[pid] = ProcessReading(
                uptime: max(0, Int(time(nil)) - Int(identity.startedAt)), cpuPercent: percent,
                residentBytes: known ? task.pti_resident_size : nil, directory: cwd,
                project: project,
                framework: framework ?? stack.framework, origin: stack.origin
            )
        }
        return readings
    }

    private func directory(_ pid: Int32) -> String? {
        var info = proc_vnodepathinfo()
        let size = Int32(MemoryLayout<proc_vnodepathinfo>.size)
        guard proc_pidinfo(pid, PROC_PIDVNODEPATHINFO, 0, &info, size) == size else { return nil }
        return withUnsafeBytes(of: info.pvi_cdir.vip_path) { bytes in
            guard bytes.first == 47 else { return nil }
            return String(bytes: bytes.prefix { $0 != 0 }, encoding: .utf8)
        }
    }

    private func detectFramework(in directory: String?, runtime: String?) -> String? {
        guard let directory, let runtime else { return nil }
        let markers: [(String, [String])]
        switch runtime {
        case "node", "bun", "deno":
            markers = [("Next.js", ["next.config.js", "next.config.mjs", "next.config.ts"]),
                       ("Nuxt", ["nuxt.config.ts", "nuxt.config.js"]),
                       ("Svelte", ["svelte.config.js", "svelte.config.ts"]),
                       ("Angular", ["angular.json"]),
                       ("Vite", ["vite.config.ts", "vite.config.js", "vite.config.mts"])]
        case "python":
            markers = [("Django", ["manage.py"]), ("Streamlit", [".streamlit/config.toml"])]
        case "ruby":
            markers = [("Rails", ["bin/rails"])]
        default:
            return nil
        }
        return markers.first { _, files in
            files.contains { FileManager.default.fileExists(atPath: directory + "/" + $0) }
        }?.0
    }

    private func attribution(_ identity: ProcessIdentity) -> (framework: String?, origin: String?) {
        var next: ProcessIdentity? = identity
        let tools = ["node", "bun", "deno", "python", "ruby", "php", "java", "swift", "cargo", "go"]
        let apps = ["Terminal", "iTerm2", "Visual Studio Code", "Cursor", "Xcode", "Warp", "Ghostty",
                    "Alacritty", "Zed", "WebStorm", "IntelliJ IDEA", "PyCharm", "WezTerm", "kitty"]
        var framework: String?
        for _ in 0..<24 {
            guard let process = next, process.owner == identity.owner else { break }
            let executable = URL(fileURLWithPath: process.path).lastPathComponent.lowercased()
            if framework == nil {
                framework = tools.first { executable == $0 || ($0 == "python" && executable.hasPrefix("python")) }
            }
            if let origin = apps.first(where: { process.path.contains("/\($0).app/") }) {
                return (framework, origin)
            }
            next = ProcessIdentity.read(process.parent)
        }
        return (framework, nil)
    }
}
