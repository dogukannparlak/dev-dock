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

@Test("Auto-pick selects the next free port when enabled and keeps conflict error when disabled")
func autoSelectsNextFreePort() async throws {
    let project = ProjectDefinition(name: "Fixture", rootPath: FileManager.default.temporaryDirectory.path)
    let supervisor = ServiceSupervisor()
    let port = try await supervisor.nextFreePort(after: 46_400)
    let holder = ServiceRule(
        name: "Holder", command: "/usr/bin/nc -lk 127.0.0.1 {PORT} & wait", defaultPort: port
    )
    let candidate = ServiceRule(
        name: "Candidate", command: #"/usr/bin/nc -lk 127.0.0.1 "$PORT""#, defaultPort: port
    )
    let holderKey = ServiceRunKey(projectID: project.id, serviceID: holder.id)
    let candidateKey = ServiceRunKey(projectID: project.id, serviceID: candidate.id)

    do {
        _ = try await supervisor.start(project: project, rule: holder)
        _ = try await waitForSnapshot(supervisor, key: holderKey) {
            $0.listeners.contains { $0.port == port }
        }

        do {
            _ = try await supervisor.start(project: project, rule: candidate, autoSelectFreePort: false)
            Issue.record("Expected conflict when autoSelectFreePort is disabled")
        } catch LaunchError.portOccupied(let conflict) {
            #expect(conflict.port == port)
        }

        let started = try await supervisor.start(project: project, rule: candidate, autoSelectFreePort: true)
        let chosenPort = try #require(started.requestedPort)
        #expect(chosenPort > port)

        let ready = try await waitForSnapshot(supervisor, key: candidateKey) {
            $0.listeners.contains { $0.port == chosenPort }
        }
        #expect(ready.state == .running(pid: ready.listeners.first!.pid, port: chosenPort))
    } catch {
        await stopFixtures(supervisor)
        throw error
    }
    await stopFixtures(supervisor)
}

@Test("Web interface heuristic hides browser links for databases and detects web listeners")
func webInterfaceHeuristicFiltersNonWebPorts() {
    let postgres = ServiceRule(name: "DB", command: "postgres -D data", defaultPort: 5432)
    let dbListener = PortListener(pid: 42, command: "postgres", address: "127.0.0.1:5432", port: 5432, identity: nil)
    var dbSnapshot = ServiceSnapshot(state: .running(pid: 42, port: 5432), requestedPort: 5432)
    dbSnapshot.listeners = [dbListener]
    #expect(postgres.browserURL(for: dbSnapshot) == nil)
    #expect(dbListener.probableWebURL() == nil)

    let customDB = ServiceRule(
        name: "DB UI", command: "postgres", defaultPort: 5432, browserTemplate: "http://localhost:{PORT}"
    )
    #expect(customDB.browserURL(for: dbSnapshot)?.absoluteString == "http://localhost:5432")

    let webListener = PortListener(pid: 43, command: "node", address: "127.0.0.1:3000", port: 3000, identity: nil)
    #expect(webListener.probableWebURL()?.absoluteString == "http://localhost:3000")

    let tlsServer = ServiceRule(name: "API", command: "make server", defaultPort: 8000)
    let apiListener = PortListener(pid: 44, command: "Python", address: "127.0.0.1:8000", port: 8000, identity: nil)
    var httpsSnapshot = ServiceSnapshot(state: .running(pid: 44, port: 8000), requestedPort: 8000)
    httpsSnapshot.listeners = [apiListener]
    httpsSnapshot.detectedScheme = .https
    #expect(tlsServer.browserURL(for: httpsSnapshot)?.absoluteString == "https://localhost:8000")

    httpsSnapshot.detectedScheme = .tcp
    #expect(tlsServer.browserURL(for: httpsSnapshot) == nil)

    let controlCenter = PortListener(
        pid: 658, command: "ControlCenter", address: "0.0.0.0:5000", port: 5000, identity: nil
    )
    #expect(controlCenter.probableWebURL() == nil)
}
