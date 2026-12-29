import Darwin
import Foundation

struct ProcessIdentity: Equatable, Sendable {
    let pid: Int32
    let parent: Int32
    let group: Int32
    let owner: UInt32
    let realOwner: UInt32
    let savedOwner: UInt32
    let startedAt: UInt64
    let microseconds: UInt64
    let path: String

    static func read(_ pid: Int32) -> Self? {
        guard pid > 1 else { return nil }
        var info = proc_bsdinfo()
        let size = Int32(MemoryLayout<proc_bsdinfo>.size)
        guard proc_pidinfo(pid, PROC_PIDTBSDINFO, 0, &info, size) == size,
              info.pbi_status != SZOMB else { return nil }
        var buffer = [UInt8](repeating: 0, count: Int(MAXPATHLEN) * 4)
        let count = proc_pidpath(pid, &buffer, UInt32(buffer.count))
        let path = count > 0 ? String(bytes: buffer.prefix { $0 != 0 }, encoding: .utf8) ?? "" : ""
        return Self(
            pid: pid, parent: Int32(info.pbi_ppid), group: Int32(info.pbi_pgid),
            owner: info.pbi_uid, realOwner: info.pbi_ruid, savedOwner: info.pbi_svuid,
            startedAt: info.pbi_start_tvsec, microseconds: info.pbi_start_tvusec, path: path
        )
    }

    var canStopExternal: Bool {
        // Yalnız tanınan geliştirici süreçleri ve etkileşimli kabuk kökeni.
        let name = URL(fileURLWithPath: path).lastPathComponent
        let developerProcesses = ["node", "bun", "deno", "ruby", "php", "python", "python3"]
        guard owner == getuid(), realOwner == owner, savedOwner == owner, pid != getpid(), !path.isEmpty,
              developerProcesses.contains(name) || name.range(of: #"^python3\.[0-9]+$"#,
                                                               options: .regularExpression) != nil else {
            return false
        }
        var ancestor = parent
        for _ in 0..<16 {
            guard let process = Self.read(ancestor), process.owner == owner else { return false }
            let executable = URL(fileURLWithPath: process.path).lastPathComponent
            if ["zsh", "bash", "fish", "sh"].contains(executable) {
                return process.parent > 1 && isInteractiveShell(process.pid)
            }
            ancestor = process.parent
        }
        return false
    }

    private func isInteractiveShell(_ pid: Int32) -> Bool {
        var info = proc_bsdinfo()
        let size = Int32(MemoryLayout<proc_bsdinfo>.size)
        guard proc_pidinfo(pid, PROC_PIDTBSDINFO, 0, &info, size) == size else { return false }
        return (info.pbi_flags & UInt32(PROC_FLAG_CONTROLT)) != 0
    }
}
