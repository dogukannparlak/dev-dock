import Darwin
import Foundation

struct TCPPortMonitor {
    func listeners() throws -> [PortListener] {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/sbin/lsof")
        process.arguments = ["-nP", "-S", "2", "-iTCP", "-sTCP:LISTEN", "-FpcPn"]
        let output = Pipe()
        process.standardOutput = output
        process.standardError = output
        do {
            try process.run()
        } catch {
            throw LaunchError.portInspectionFailed
        }
        let data = output.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()
        guard process.terminationReason == .exit,
              process.terminationStatus == 0 || (process.terminationStatus == 1 && data.isEmpty) else {
            throw LaunchError.portInspectionFailed
        }
        guard let text = String(data: data, encoding: .utf8) else { throw LaunchError.portInspectionFailed }
        var pid: Int32?
        var command = ""
        var identity: ProcessIdentity?
        var result: [PortListener] = []
        for line in text.split(whereSeparator: \.isNewline) {
            switch line.first {
            case "p":
                pid = Int32(line.dropFirst())
                identity = pid.flatMap(ProcessIdentity.read)
                command = ""
            case "c":
                command = String(line.dropFirst())
            case "n":
                let address = String(line.dropFirst())
                if let pid, let suffix = address.split(separator: ":").last, let port = Int(suffix) {
                    result.append(PortListener(pid: pid, command: command, address: address,
                                               port: port, identity: identity))
                }
            default:
                break
            }
        }
        return result
    }

    // lsof'un göremediği dinleyicileri de iki adres ailesinde bağlanarak denetle.
    func isBindable(_ port: Int) throws -> Bool {
        try probe(port, family: AF_INET) && probe(port, family: AF_INET6)
    }

    private func probe(_ port: Int, family: Int32) throws -> Bool {
        let descriptor = socket(family, SOCK_STREAM, IPPROTO_TCP)
        guard descriptor >= 0 else {
            if family == AF_INET6 && errno == EAFNOSUPPORT { return true }
            throw LaunchError.portInspectionFailed
        }
        defer { close(descriptor) }
        var option: Int32 = 1
        let optionSize = socklen_t(MemoryLayout.size(ofValue: option))
        guard setsockopt(descriptor, SOL_SOCKET, SO_REUSEADDR, &option, optionSize) == 0 else {
            throw LaunchError.portInspectionFailed
        }
        let result: Int32
        if family == AF_INET {
            var address = sockaddr_in()
            address.sin_len = UInt8(MemoryLayout<sockaddr_in>.size)
            address.sin_family = sa_family_t(AF_INET)
            address.sin_port = in_port_t(port).bigEndian
            result = bindAddress(descriptor, &address)
        } else {
            guard setsockopt(descriptor, IPPROTO_IPV6, IPV6_V6ONLY, &option, optionSize) == 0 else {
                throw LaunchError.portInspectionFailed
            }
            var address = sockaddr_in6()
            address.sin6_len = UInt8(MemoryLayout<sockaddr_in6>.size)
            address.sin6_family = sa_family_t(AF_INET6)
            address.sin6_port = in_port_t(port).bigEndian
            result = bindAddress(descriptor, &address)
        }
        if result == 0 { return true }
        if errno == EADDRINUSE || errno == EACCES { return false }
        throw LaunchError.portInspectionFailed
    }

    private func bindAddress<Address>(_ descriptor: Int32, _ address: inout Address) -> Int32 {
        withUnsafePointer(to: &address) { pointer in
            pointer.withMemoryRebound(to: sockaddr.self, capacity: 1) {
                bind(descriptor, $0, socklen_t(MemoryLayout<Address>.size))
            }
        }
    }
}
