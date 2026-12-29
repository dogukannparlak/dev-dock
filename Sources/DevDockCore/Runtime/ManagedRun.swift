import Darwin

struct ManagedRun {
    var group: ProcessGroup
    let kind: ServiceRule.Kind
    let port: Int?
    let started: ContinuousClock.Instant
    let deadline: ContinuousClock.Instant
    var readiness: StartupChecks
    var schemeProbe: SchemeProbe?
    var healthProbe: HealthProbe?
    var nextHealthCheck: ContinuousClock.Instant?
    var stopDeadline: ContinuousClock.Instant?
    var stopRequested = false
    var forced = false

    mutating func beginStop(at now: ContinuousClock.Instant, requested: Bool) throws {
        stopRequested = stopRequested || requested
        guard stopDeadline == nil else { return }
        cancelProbes()
        try group.send(SIGTERM)
        stopDeadline = now.advanced(by: .seconds(3))
    }

    func cancelProbes() {
        readiness.cancel()
        schemeProbe?.task.cancel()
        healthProbe?.task.cancel()
    }

    mutating func escalateIfNeeded(at now: ContinuousClock.Instant) throws {
        guard let stopDeadline, now >= stopDeadline, !forced else { return }
        try group.send(SIGKILL)
        forced = true
    }
}
