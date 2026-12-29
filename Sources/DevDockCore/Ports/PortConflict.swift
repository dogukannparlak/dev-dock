public struct PortListener: Equatable, Sendable {
    public let pid: Int32
    public let command: String
    public let address: String
    public let port: Int
    let identity: ProcessIdentity?

    public var executablePath: String? {
        guard let path = identity?.path, !path.isEmpty else { return nil }
        return path
    }
}

public struct PortConflict: Equatable, Sendable {
    public let port: Int
    public let listeners: [PortListener]
    public let canChangePort: Bool
    public let canStopHolder: Bool
}
