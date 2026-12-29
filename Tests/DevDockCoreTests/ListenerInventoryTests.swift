import Darwin
@testable import DevDockCore
import Foundation
import Testing

@Test("A passive inventory never grants ownership to an external listener")
func passiveListenerInventory() async throws {
    let supervisor = ServiceSupervisor()
    let port = try await supervisor.nextFreePort(after: 48_600)
    let project = ProjectDefinition(name: "Checkout", rootPath: FileManager.default.temporaryDirectory.path)
    let rule = ServiceRule(name: "Server", command: "exec /usr/bin/nc -lk 127.0.0.1 {PORT}", defaultPort: port)
    let key = ServiceRunKey(projectID: project.id, serviceID: rule.id)
    _ = try await supervisor.start(project: project, rule: rule)
    do {
        let ready = try await waitForSnapshot(supervisor, key: key) { !$0.listeners.isEmpty }
        let listener = try #require(ready.listeners.first)
        let local = try await supervisor.inventory(projects: [project], pinned: [port])
        #expect(local.managed.contains(listener.pid))
        #expect(local.conflicts[port]?.canStopHolder == true)
        #expect(local.processes[listener.pid]?.residentBytes != nil)
        let observer = ServiceSupervisor()
        let external = try await observer.inventory(projects: [project], pinned: [port])
        #expect(external.managed.isEmpty)
        #expect(external.conflicts[port]?.canStopHolder == false)
        #expect(external.listeners.contains { $0.address == "127.0.0.1:\(port)" && $0.pid == listener.pid })
        try await supervisor.stop(key)
        let ended = try await waitForSnapshot(supervisor, key: key) { !$0.state.isActive }
        #expect(ended.remainingListeners.isEmpty)
        #expect(ended.unverifiedPorts.isEmpty)
        #expect(ended.leaderPID == nil)
    } catch {
        try? await supervisor.stop(key)
        _ = try? await waitForSnapshot(supervisor, key: key) { !$0.state.isActive }
        throw error
    }
}

@Test("A checkout path has to match component boundaries and ambiguous projects are left unassigned")
func checkoutAttribution() {
    let rule = ServiceRule(name: "web", command: "npm run dev")
    let project = ProjectDefinition(name: "First", rootPath: "/work/app", services: [rule])
    let second = ProjectDefinition(name: "Second", rootPath: "/work/app/web", services: [rule])
    #expect(ProcessReading.match("/work/app/web", command: "node", projects: [project]) == "First")
    #expect(ProcessReading.match("/work/app2", command: "node", projects: [project]) == nil)
    #expect(ProcessReading.match("/work/app/web", command: "node", projects: [project, second]) == nil)
    #expect(ProcessReading.match("/work/app/web", command: "other", projects: [project]) == nil)
}

@Test("Exit reports a replacement without stopping another supervisor's listener")
func reportsRemainingListener() async throws {
    let original = ServiceSupervisor()
    let replacement = ServiceSupervisor()
    let port = try await original.nextFreePort(after: 48_700)
    let project = ProjectDefinition(name: "Fixture", rootPath: FileManager.default.temporaryDirectory.path)
    let waiting = ServiceRule(name: "Waiting", command: "exec /bin/sleep 30", defaultPort: port)
    let listener = ServiceRule(name: "Other", command: "exec /usr/bin/nc -lk 127.0.0.1 {PORT}", defaultPort: port)
    let firstKey = ServiceRunKey(projectID: project.id, serviceID: waiting.id)
    let secondKey = ServiceRunKey(projectID: project.id, serviceID: listener.id)
    do {
        _ = try await original.start(project: project, rule: waiting)
        _ = try await replacement.start(project: project, rule: listener)
        let other = try await waitForSnapshot(replacement, key: secondKey) { !$0.listeners.isEmpty }
        try await original.stop(firstKey)
        let ended = try await waitForSnapshot(original, key: firstKey) { !$0.state.isActive }
        #expect(ended.remainingListeners == other.listeners)
        #expect(ended.listeners.isEmpty)
        #expect(await replacement.activeKeys() == [secondKey])
        try await replacement.stop(secondKey)
        _ = try await waitForSnapshot(replacement, key: secondKey) { !$0.state.isActive }
    } catch {
        try? await original.stop(firstKey)
        try? await replacement.stop(secondKey)
        _ = try? await waitForSnapshot(original, key: firstKey) { !$0.state.isActive }
        _ = try? await waitForSnapshot(replacement, key: secondKey) { !$0.state.isActive }
        throw error
    }
}
