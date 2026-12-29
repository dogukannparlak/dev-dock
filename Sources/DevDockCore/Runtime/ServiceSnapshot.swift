import Foundation

public struct ServiceSnapshot: Equatable, Sendable {
    public internal(set) var state: ServiceRuntimeState = .stopped
    public internal(set) var requestedPort: Int?
    public internal(set) var listeners: [PortListener] = []
    public internal(set) var output = ""
    public internal(set) var lineTimes: [Date] = []
    public internal(set) var session: UUID?
    public internal(set) var error: LaunchError?
    public internal(set) var exitSignal: Int32?

    public internal(set) var leaderPID: Int32?
    public internal(set) var detectedScheme: EndpointScheme?
    public internal(set) var health: ServiceHealth = .unknown
    public internal(set) var remainingListeners: [PortListener] = []
    public internal(set) var unverifiedPorts = [Int]()
    var observedPorts = Set<Int>()

    public init() {}

    init(state: ServiceRuntimeState, requestedPort: Int?, error: LaunchError? = nil) {
        self.state = state
        self.requestedPort = requestedPort
        self.error = error
    }
}
