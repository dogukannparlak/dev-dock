import Darwin
import DevDockPTY
import Foundation

struct ProcessGroup {
    let pid: Int32
    let session: UUID?
    private var output: Int32
    private(set) var log: RedactedLog

    struct Exit {
        let code: Int32
        let signal: Int32?
    }

    init(configuration: LaunchConfiguration, interactive: Bool = false) throws {
        session = interactive ? UUID() : nil
        if interactive {
            var child: Int32 = 0
            var terminalFD: Int32 = -1
            let environment = configuration.environment.variables.map { "\($0.key)=\($0.value)" }
            try Self.withCStrings(["/bin/zsh", "-fc", configuration.command]) { argv in
                try Self.withCStrings(environment) { envp in
                    try Self.check(devdock_open_pty(configuration.directory.path, argv, envp, &child, &terminalFD))
                }
            }
            pid = child
            output = terminalFD
            log = RedactedLog(values: configuration.environment.redactedValues)
            return
        }
        var descriptors: [Int32] = [-1, -1]
        try Self.check(pipe(&descriptors) == 0 ? 0 : errno)
        var launched = false
        defer {
            close(descriptors[1])
            if !launched { close(descriptors[0]) }
        }
        for descriptor in descriptors {
            try Self.check(fcntl(descriptor, F_SETFD, FD_CLOEXEC) == 0 ? 0 : errno)
        }
        try Self.check(fcntl(descriptors[0], F_SETFL, O_NONBLOCK) == 0 ? 0 : errno)
        let child = try Self.spawn(configuration, writeFD: descriptors[1])
        launched = true
        self.pid = child
        self.output = descriptors[0]
        self.log = RedactedLog(values: configuration.environment.redactedValues)
    }

    func writeInput(_ text: String, session: UUID) -> Bool {
        guard self.session == session, output >= 0, !text.isEmpty, text.utf8.count <= 1024 else { return false }
        let bytes = Array(text.utf8)
        return bytes.withUnsafeBytes { Darwin.write(output, $0.baseAddress, $0.count) == $0.count }
    }

    mutating func drainOutput(finished: Bool = false) {
        guard output >= 0 else { return }
        var buffer = [UInt8](repeating: 0, count: 16 * 1024)
        for _ in 0..<8 {
            let count = read(output, &buffer, buffer.count)
            if count <= 0 { break }
            log.append(Array(buffer.prefix(count)))
        }
        if finished {
            close(output)
            output = -1
            log.append([], finished: true)
        }
    }

    mutating func clearOutput() {
        log.clear()
    }

    func exit() -> Exit? {
        var info = siginfo_t()
        guard waitid(P_PID, id_t(pid), &info, WEXITED | WNOHANG | WNOWAIT) == 0,
              info.si_pid == pid else { return nil }
        if info.si_code == CLD_EXITED { return Exit(code: info.si_status, signal: nil) }
        return Exit(code: 128 + info.si_status, signal: info.si_status)
    }

    func hasLiveMembers(leaderExited: Bool) -> Bool {
        if !leaderExited { return true }
        let group = UInt32(pid)
        let initial = proc_listpids(UInt32(PROC_PGRP_ONLY), group, nil, 0)
        guard initial > 0 else { return Darwin.kill(-pid, 0) == 0 || errno != ESRCH }
        let pidSize = MemoryLayout<Int32>.stride
        var members = [Int32](repeating: 0, count: Int(initial) / pidSize + 32)
        let capacity = members.count * pidSize
        let count = proc_listpids(UInt32(PROC_PGRP_ONLY), group, &members, Int32(capacity))
        guard count >= 0, count < capacity else { return true }
        for member in members.prefix(Int(count) / pidSize) where member > 0 && member != pid {
            var info = proc_bsdinfo()
            let size = Int32(MemoryLayout<proc_bsdinfo>.size)
            if proc_pidinfo(member, PROC_PIDTBSDINFO, 0, &info, size) == size {
                if info.pbi_pgid == group && info.pbi_status != SZOMB { return true }
            } else if getpgid(member) == pid {
                return true
            }
        }
        return false
    }

    func send(_ signal: Int32) throws {
        guard Darwin.kill(-pid, signal) == 0 || errno == ESRCH else { throw LaunchError.processStopFailed }
    }

    func reap() {
        // Lider ancak grup temizlendikten sonra reaped olur, böylece kimliği tekrar kullanılamaz.
        while waitpid(pid, nil, WNOHANG) == -1 && errno == EINTR {}
    }

    private static func spawn(_ configuration: LaunchConfiguration, writeFD: Int32) throws -> Int32 {
        var attributes: posix_spawnattr_t?
        try check(posix_spawnattr_init(&attributes))
        defer { posix_spawnattr_destroy(&attributes) }
        var signals = sigset_t()
        sigemptyset(&signals)
        try check(posix_spawnattr_setsigmask(&attributes, &signals))
        for signal in [SIGTERM, SIGINT, SIGQUIT, SIGPIPE, SIGHUP] { sigaddset(&signals, signal) }
        try check(posix_spawnattr_setsigdefault(&attributes, &signals))
        let flags = POSIX_SPAWN_SETPGROUP | POSIX_SPAWN_CLOEXEC_DEFAULT
            | POSIX_SPAWN_SETSIGMASK | POSIX_SPAWN_SETSIGDEF
        try check(posix_spawnattr_setflags(&attributes, Int16(flags)))
        try check(posix_spawnattr_setpgroup(&attributes, 0))

        var actions: posix_spawn_file_actions_t?
        try check(posix_spawn_file_actions_init(&actions))
        defer { posix_spawn_file_actions_destroy(&actions) }
        try check(posix_spawn_file_actions_addopen(&actions, STDIN_FILENO, "/dev/null", O_RDONLY, 0))
        try check(posix_spawn_file_actions_adddup2(&actions, writeFD, STDOUT_FILENO))
        try check(posix_spawn_file_actions_adddup2(&actions, writeFD, STDERR_FILENO))
        if #available(macOS 26, *) {
            try check(posix_spawn_file_actions_addchdir(&actions, configuration.directory.path))
        } else {
            try check(posix_spawn_file_actions_addchdir_np(&actions, configuration.directory.path))
        }
        let arguments = ["/bin/zsh", "-fc", configuration.command]
        let environment = configuration.environment.variables.map { "\($0.key)=\($0.value)" }
        var pid: Int32 = 0
        try withCStrings(arguments) { argv in
            try withCStrings(environment) { envp in
                try check(posix_spawn(&pid, "/bin/zsh", &actions, &attributes, argv, envp))
            }
        }
        return pid
    }

    private static func withCStrings<Result>(
        _ strings: [String], _ body: (UnsafeMutablePointer<UnsafeMutablePointer<CChar>?>) throws -> Result
    ) throws -> Result {
        var pointers: [UnsafeMutablePointer<CChar>?] = []
        defer { pointers.forEach { free($0) } }
        for string in strings {
            guard let pointer = strdup(string) else { throw LaunchError.spawnFailed(ENOMEM) }
            pointers.append(pointer)
        }
        pointers.append(nil)
        return try pointers.withUnsafeMutableBufferPointer { buffer in
            // argv/envp baştaki dizge olmasa bile sonda bir NULL işaretçisi içerir.
            guard let address = buffer.baseAddress else { throw LaunchError.spawnFailed(EINVAL) }
            return try body(address)
        }
    }

    private static func check(_ code: Int32) throws {
        if code != 0 { throw LaunchError.spawnFailed(code) }
    }
}
