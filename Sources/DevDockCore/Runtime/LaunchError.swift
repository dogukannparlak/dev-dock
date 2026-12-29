public enum LaunchError: Error, Equatable, Sendable {
    case invalidChecks
    case invalidCommand
    case invalidWorkingDirectory
    case invalidPort
    case missingPort
    case portOverrideUnavailable
    case invalidEnvironment
    case invalidEnvFile(path: String, line: Int?)
    case portOccupied(PortConflict)
    case portInspectionFailed
    case noFreePort
    case processChanged
    case processStopFailed
    case spawnFailed(Int32)
    case exitedBeforeReady
    case startupTimedOut
}
