import Darwin
import Foundation

/// Pencere ve menü çubuğunun paylaştığı çalıştırma sahipliği.
public actor ServiceSupervisor {
    private let monitor = TCPPortMonitor()
    private let clock = ContinuousClock()
    private var runs: [ServiceRunKey: ManagedRun] = [:]
    private var snapshots: [ServiceRunKey: ServiceSnapshot] = [:]
    private var externalStops: [Int32: ProcessIdentity] = [:]

    public init() {}

    public func preview(
        project: ProjectDefinition, rule: ServiceRule, port: Int? = nil
    ) throws -> LaunchEnvironment {
        try LaunchConfiguration(project: project, rule: rule, override: port).environment
    }

    @discardableResult
    public func start(
        project: ProjectDefinition, rule: ServiceRule, port: Int? = nil
    ) throws -> ServiceSnapshot {
        let key = ServiceRunKey(projectID: project.id, serviceID: rule.id)
        if runs[key] != nil { return snapshots[key] ?? ServiceSnapshot() }
        do {
            let configuration = try LaunchConfiguration(project: project, rule: rule, override: port)
            if let requested = configuration.port {
                try verifyAvailable(requested, canChangePort: rule.canOverridePort)
            }
            let group = try ProcessGroup(configuration: configuration)
            let now = clock.now
            runs[key] = ManagedRun(
                group: group, kind: rule.kind, port: configuration.port, started: now,
                deadline: now.advanced(by: .seconds(max(1, rule.startupTimeout)))
            )
            let state: ServiceRuntimeState = configuration.port == nil ? .running(pid: group.pid, port: nil) : .starting
            let snapshot = ServiceSnapshot(state: state, requestedPort: configuration.port)
            snapshots[key] = snapshot
            return snapshot
        } catch let error as LaunchError {
            snapshots[key] = ServiceSnapshot(state: .blocked, requestedPort: port ?? rule.effectivePort, error: error)
            throw error
        }
    }

    public func nextFreePort(after port: Int) throws -> Int {
        guard (1..<65535).contains(port) else { throw LaunchError.noFreePort }
        let reserved = Set(runs.values.compactMap(\.port) + (try monitor.listeners()).map(\.port))
        for candidate in (port + 1)...min(port + 100, 65535) where !reserved.contains(candidate) {
            if try monitor.isBindable(candidate) { return candidate }
        }
        throw LaunchError.noFreePort
    }

    public func stop(_ key: ServiceRunKey) throws {
        guard var run = runs[key] else { return }
        try run.beginStop(at: clock.now, requested: true)
        runs[key] = run
        snapshots[key]?.state = .stopping
    }

    public func activeKeys(projectID: UUID? = nil) -> [ServiceRunKey] {
        runs.filter { projectID == nil || projectID == $0.key.projectID }
            .sorted { $0.value.started > $1.value.started }
            .map(\.key)
    }

    public func clearOutput(_ key: ServiceRunKey) {
        runs[key]?.group.clearOutput()
        snapshots[key]?.output = ""
    }

    public func refresh() -> [ServiceRunKey: ServiceSnapshot] {
        let portScan = runs.values.contains { $0.port != nil } ? try? monitor.listeners() : []
        let now = clock.now
        for key in Array(runs.keys) {
            guard var run = runs[key], var snapshot = snapshots[key] else { continue }
            let ended = update(&run, snapshot: &snapshot, listeners: portScan, now: now)
            snapshots[key] = snapshot
            runs[key] = ended ? nil : run
        }
        return snapshots
    }

    private func verifyAvailable(_ port: Int, canChangePort: Bool) throws {
        let listeners = try monitor.listeners().filter { $0.port == port }
        let reserved = runs.values.contains { $0.port == port }
        guard listeners.isEmpty, !reserved, try monitor.isBindable(port) else {
            let pids = Set(listeners.map(\.pid))
            let canStop = pids.count == 1 && listeners.first?.identity.map { identity in
                managedKey(group: identity.group) != nil || identity.canStopExternal
            } == true
            throw LaunchError.portOccupied(
                PortConflict(port: port, listeners: listeners, canChangePort: canChangePort, canStopHolder: canStop)
            )
        }
    }

    private func update(
        _ run: inout ManagedRun, snapshot: inout ServiceSnapshot,
        listeners: [PortListener]?, now: ContinuousClock.Instant
    ) -> Bool {
        let exit = run.group.exit()
        if let listeners {
            snapshot.listeners = listeners.filter { $0.identity?.group == run.group.pid }
        }
        let live = run.group.hasLiveMembers(leaderExited: exit != nil)
        run.group.drainOutput(finished: !live)
        snapshot.output = run.group.log.text
        if !live, let exit {
            run.group.reap()
            finish(&snapshot, run: run, exit: exit)
            return true
        }
        do {
            try advance(&run, snapshot: &snapshot, listeners: listeners, leaderExited: exit != nil, now: now)
        } catch {
            snapshot.error = .processStopFailed
        }
        return false
    }

    private func advance(
        _ run: inout ManagedRun, snapshot: inout ServiceSnapshot, listeners: [PortListener]?,
        leaderExited: Bool, now: ContinuousClock.Instant
    ) throws {
        if run.stopDeadline != nil {
            try run.escalateIfNeeded(at: now)
            return
        }
        if leaderExited {
            try run.beginStop(at: now, requested: false)
            snapshot.state = .stopping
            return
        }
        switch snapshot.state {
        case .starting, .running:
            try checkReadiness(&run, snapshot: &snapshot, listeners: listeners, now: now)
        default:
            break
        }
    }

    private func checkReadiness(
        _ run: inout ManagedRun, snapshot: inout ServiceSnapshot,
        listeners: [PortListener]?, now: ContinuousClock.Instant
    ) throws {
        if let port = run.port, let listeners {
            let holders = listeners.filter { $0.port == port }
            let otherHolders = holders.filter { $0.identity?.group != run.group.pid }
            if snapshot.state == .starting, !otherHolders.isEmpty,
               otherHolders.allSatisfy({ $0.identity != nil }) {
                snapshot.error = .portOccupied(
                    PortConflict(port: port, listeners: otherHolders, canChangePort: false, canStopHolder: false)
                )
                try run.beginStop(at: now, requested: false)
                snapshot.state = .stopping
                return
            }
            if let ownListener = holders.first(where: { $0.identity?.group == run.group.pid }) {
                snapshot.state = .running(pid: ownListener.pid, port: ownListener.port)
            } else if case .running = snapshot.state {
                snapshot.state = .running(pid: run.group.pid, port: nil)
            }
        }
        let requiresReadiness = snapshot.state == .starting || run.kind == .job
        if requiresReadiness && now >= run.deadline {
            snapshot.error = .startupTimedOut
            try run.beginStop(at: now, requested: false)
            snapshot.state = .stopping
        }
    }

    private func finish(_ snapshot: inout ServiceSnapshot, run: ManagedRun, exit: ProcessGroup.Exit) {
        let wasStarting = snapshot.state == .starting
        snapshot.listeners.removeAll()
        snapshot.exitSignal = exit.signal
        if wasStarting && !run.stopRequested && snapshot.error == nil {
            snapshot.error = .exitedBeforeReady
        }
        if run.stopRequested {
            snapshot.state = .stopped
        } else if snapshot.error != nil || exit.code != 0 || wasStarting {
            snapshot.state = .failed(exitCode: exit.code)
        } else {
            snapshot.state = run.kind == .job ? .completed : .stopped
        }
    }

    private func managedKey(group: Int32) -> ServiceRunKey? {
        runs.first { $0.value.group.pid == group }?.key
    }

    /// false: aynı harici süreç hâlâ dinliyor ve ayrı bir zorla durdurma onayı gerekir.
    public func freePort(_ conflict: PortConflict, force: Bool = false) async throws -> Bool {
        guard conflict.canStopHolder, let identity = conflict.listeners.first?.identity else {
            throw LaunchError.processChanged
        }
        guard let holders = try recheck(conflict.port, identity: identity) else { return true }
        if let key = managedKey(group: identity.group) {
            guard !force else { throw LaunchError.processChanged }
            try stop(key)
            return try await waitForAvailable(conflict.port, identity: identity, managedKey: key)
        }
        guard holders.allSatisfy({ $0.identity == identity }), identity.canStopExternal,
              ProcessIdentity.read(identity.pid) == identity,
              !force || externalStops[identity.pid] == identity else {
            throw LaunchError.processChanged
        }
        if Darwin.kill(identity.pid, force ? SIGKILL : SIGTERM) != 0 && errno != ESRCH {
            throw LaunchError.processStopFailed
        }
        externalStops = externalStops.filter { ProcessIdentity.read($0.key) == $0.value }
        externalStops[identity.pid] = nil
        let isAvailable = try await waitForAvailable(conflict.port, identity: identity, managedKey: nil)
        if force && !isAvailable { throw LaunchError.processStopFailed }
        if !force && !isAvailable { externalStops[identity.pid] = identity }
        return isAvailable
    }

    private func recheck(_ port: Int, identity: ProcessIdentity) throws -> [PortListener]? {
        let holders = try monitor.listeners().filter { $0.port == port }
        if holders.isEmpty {
            guard try monitor.isBindable(port) else { throw LaunchError.processChanged }
            return nil
        }
        guard holders.allSatisfy({ $0.identity == identity }) else { throw LaunchError.processChanged }
        return holders
    }

    private func waitForAvailable(_ port: Int, identity: ProcessIdentity, managedKey: ServiceRunKey?) async throws
        -> Bool {
        let deadline = clock.now.advanced(by: .seconds(managedKey == nil ? 3 : 5))
        repeat {
            if let managedKey {
                _ = refresh()
                if runs[managedKey] == nil, try recheck(port, identity: identity) == nil { return true }
            } else if try recheck(port, identity: identity) == nil {
                return true
            }
            try await Task.sleep(for: .milliseconds(200))
        } while clock.now < deadline
        if managedKey != nil { throw LaunchError.processStopFailed }
        return false
    }
}
