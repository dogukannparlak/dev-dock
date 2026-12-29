import Darwin
@testable import DevDockCore
import Foundation
import Testing

@Test("A real process-group listener blocks another run, permits an override, and stops cleanly")
func managesTCPListener() async throws {
    let project = ProjectDefinition(name: "Fixture", rootPath: FileManager.default.temporaryDirectory.path)
    let supervisor = ServiceSupervisor()
    let port = try await supervisor.nextFreePort(after: 46_000)
    let first = ServiceRule(
        name: "First", command: "/usr/bin/nc -lk 127.0.0.1 {PORT} & wait", defaultPort: port
    )
    let second = ServiceRule(
        name: "Second", command: #"/usr/bin/nc -lk 127.0.0.1 "$PORT""#, defaultPort: port
    )
    let firstKey = ServiceRunKey(projectID: project.id, serviceID: first.id)
    let secondKey = ServiceRunKey(projectID: project.id, serviceID: second.id)

    do {
        let starting = try await supervisor.start(project: project, rule: first)
        #expect(starting.state == .starting)
        let ready = try await waitForSnapshot(supervisor, key: firstKey) {
            if case .running = $0.state { return true }
            return !$0.state.isActive
        }
        let listener = try #require(ready.listeners.first { $0.port == port })
        #expect(ready.state == .running(pid: listener.pid, port: port))
        let duplicate = try await supervisor.start(project: project, rule: first)
        #expect(duplicate.state == ready.state)

        do {
            _ = try await supervisor.start(project: project, rule: second)
            Issue.record("Expected a conflict with the fixture listener")
        } catch LaunchError.portOccupied(let conflict) {
            #expect(conflict.listeners.contains { $0.pid == listener.pid })
            #expect(conflict.canChangePort)
            #expect(conflict.canStopHolder)
        }

        let replacement = try await supervisor.nextFreePort(after: port)
        _ = try await supervisor.start(project: project, rule: second, port: replacement)
        let overridden = try await waitForSnapshot(supervisor, key: secondKey) {
            $0.listeners.contains { $0.port == replacement }
        }
        #expect(overridden.requestedPort == replacement)
        #expect(second.defaultPort == port)

        try await supervisor.stop(firstKey)
        let stopped = try await waitForSnapshot(supervisor, key: firstKey) { !$0.state.isActive }
        #expect(stopped.state == .stopped)
        #expect(try TCPPortMonitor().isBindable(port))
        #expect(ProcessIdentity.read(listener.pid) == nil)
    } catch {
        await stopFixtures(supervisor)
        throw error
    }
    await stopFixtures(supervisor)
}

@Test("Startup timeout stops only the managed attempt")
func startupTimeoutStopsAttempt() async throws {
    let project = ProjectDefinition(name: "Fixture", rootPath: FileManager.default.temporaryDirectory.path)
    let supervisor = ServiceSupervisor()
    let port = try await supervisor.nextFreePort(after: 46_200)
    let rule = ServiceRule(name: "No listener", command: "/bin/sleep 30", defaultPort: port, startupTimeout: 1)
    let key = ServiceRunKey(projectID: project.id, serviceID: rule.id)
    _ = try await supervisor.start(project: project, rule: rule)
    do {
        let stopped = try await waitForSnapshot(supervisor, key: key) { !$0.state.isActive }
        #expect(stopped.error == .startupTimedOut)
        #expect(await supervisor.activeKeys().isEmpty)
    } catch {
        await stopFixtures(supervisor)
        throw error
    }
}

@Test("Shutdown escalates only within the owned process group")
func escalatesOwnedStop() async throws {
    let project = ProjectDefinition(name: "Fixture", rootPath: FileManager.default.temporaryDirectory.path)
    let supervisor = ServiceSupervisor()
    let rule = ServiceRule(name: "Signal fixture", command: "trap '' TERM; print ready; /bin/sleep 30")
    let key = ServiceRunKey(projectID: project.id, serviceID: rule.id)
    _ = try await supervisor.start(project: project, rule: rule)
    do {
        _ = try await waitForSnapshot(supervisor, key: key) { $0.output.contains("ready") }
        try await supervisor.stop(key)
        let stopped = try await waitForSnapshot(supervisor, key: key) { !$0.state.isActive }
        #expect(stopped.state == .stopped)
        #expect(stopped.exitSignal == SIGKILL)
    } catch {
        await stopFixtures(supervisor)
        throw error
    }
}

func makeFixtureDirectory() throws -> URL {
    let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
    try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
    return root
}

func waitForSnapshot(
    _ supervisor: ServiceSupervisor, key: ServiceRunKey,
    matching predicate: (ServiceSnapshot) -> Bool
) async throws -> ServiceSnapshot {
    let deadline = ContinuousClock.now.advanced(by: .seconds(8))
    repeat {
        if let snapshot = await supervisor.refresh()[key], predicate(snapshot) { return snapshot }
        try await Task.sleep(for: .milliseconds(80))
    } while ContinuousClock.now < deadline
    throw LaunchError.startupTimedOut
}

private func stopFixtures(_ supervisor: ServiceSupervisor) async {
    for key in await supervisor.activeKeys() {
        try? await supervisor.stop(key)
        _ = try? await waitForSnapshot(supervisor, key: key) { !$0.state.isActive }
    }
}
