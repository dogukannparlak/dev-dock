import Darwin
import Foundation

public struct ListenerInventory: Sendable {
    public let listeners: [PortListener]
    public let managed: Set<Int32>
    public let conflicts: [Int: PortConflict]
    public let unknownPorts: Set<Int>
    public let processes: [Int32: ProcessReading]
}

// Pasif görünüm için libproc. Başlatma ve sinyal öncesi denetimler lsof ile kalır.
struct PassiveScanner {
    func listeners() throws -> [PortListener] {
        let count = proc_listallpids(nil, 0)
        guard count > 0 else { throw LaunchError.portInspectionFailed }
        var pids = [Int32](repeating: 0, count: Int(count) + 128)
        let bytes = Int32(pids.count * MemoryLayout<Int32>.stride)
        let actual = proc_listallpids(&pids, bytes)
        guard actual > 0, actual < pids.count else { throw LaunchError.portInspectionFailed }
        var result = [PortListener]()
        for pid in pids.prefix(Int(actual)) where pid > 1 {
            let size = proc_pidinfo(pid, PROC_PIDLISTFDS, 0, nil, 0)
            guard size > 0 else { continue }
            let stride = MemoryLayout<proc_fdinfo>.stride
            var descriptors = Array(repeating: proc_fdinfo(), count: Int(size) / stride + 32)
            let capacity = Int32(descriptors.count * stride)
            let used = proc_pidinfo(pid, PROC_PIDLISTFDS, 0, &descriptors, capacity)
            guard used > 0 else { continue }
            for item in descriptors.prefix(Int(used) / stride) where item.proc_fdtype == PROX_FDTYPE_SOCKET {
                if let listener = readSocket(pid, item.proc_fd) {
                    result.append(listener)
                }
            }
        }
        return result.sorted { ($0.port, $0.pid, $0.address) < ($1.port, $1.pid, $1.address) }
    }

    private func readSocket(_ pid: Int32, _ descriptor: Int32) -> PortListener? {
        var socket = socket_fdinfo()
        let size = Int32(MemoryLayout<socket_fdinfo>.size)
        guard proc_pidfdinfo(pid, descriptor, PROC_PIDFDSOCKETINFO, &socket, size) == size,
              socket.psi.soi_kind == SOCKINFO_TCP,
              socket.psi.soi_proto.pri_tcp.tcpsi_state == TSI_S_LISTEN else { return nil }
        let info = socket.psi.soi_proto.pri_tcp.tcpsi_ini
        let port = Int(UInt16(bigEndian: UInt16(truncatingIfNeeded: info.insi_lport)))
        let family = socket.psi.soi_family
        var bytes = [CChar](repeating: 0, count: Int(INET6_ADDRSTRLEN))
        let length = socklen_t(bytes.count)
        if family == AF_INET {
            var address = info.insi_laddr.ina_46.i46a_addr4
            guard inet_ntop(family, &address, &bytes, length) != nil else { return nil }
        } else if family == AF_INET6 {
            var address = info.insi_laddr.ina_6
            guard inet_ntop(family, &address, &bytes, length) != nil else { return nil }
        } else {
            return nil
        }
        let raw = bytes.prefix { $0 != 0 }.map { UInt8(bitPattern: $0) }
        guard let host = String(bytes: raw, encoding: .utf8) else { return nil }
        let address = family == AF_INET ? "\(host):\(port)" : "[\(host)]:\(port)"
        let identity = ProcessIdentity.read(pid)
        let name = identity.flatMap { $0.path.isEmpty ? nil : URL(fileURLWithPath: $0.path).lastPathComponent }
        return PortListener(pid: pid, command: name ?? "—", address: address, port: port, identity: identity)
    }
}
