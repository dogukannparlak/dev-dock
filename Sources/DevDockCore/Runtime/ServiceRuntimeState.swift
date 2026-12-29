/// Bir servisin anlık çalışma durumu.
public enum ServiceRuntimeState: Equatable, Sendable {
    case stopped
    case starting
    case running(pid: Int32, port: Int?)
    case stopping
    case completed
    case blocked
    case failed(exitCode: Int32)

    public var isActive: Bool {
        switch self {
        case .starting, .running, .stopping:
            return true
        case .stopped, .completed, .blocked, .failed:
            return false
        }
    }
}
