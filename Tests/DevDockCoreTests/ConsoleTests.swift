import Darwin
@testable import DevDockCore
import Foundation
import Testing

@Test("Console formatting preserves receipt time across chunks, filters visible text and limits links")
func formatsConsole() throws {
    var log = RedactedLog(values: ["hidden"])
    let now = Date.now
    log.append(Array("info\n\u{1B}[31mER".utf8), at: now)
    log.append(Array("ROR\u{1B}[0m hid".utf8))
    log.append(Array("den http://localhost:8001/api\r\nWARN next".utf8))
    let entries = ConsoleLine.filtered(log.text, times: log.lineTimes, search: "API", severity: "error")
    #expect(entries.count == 1)
    let line = try #require(entries.first)
    #expect(line.time == now)
    #expect(line.spans.first?.color == 1)
    #expect(line.text == "ERROR •••••• http://localhost:8001/api")
    #expect(ConsoleLine.localURLs(in: line.text).first?.1.port == 8001)
    #expect(ConsoleLine.localURLs(in: "http://localhost:8001@example.org http://localhost:70000").isEmpty)
    log.append(Array(String(repeating: "q\n", count: 40_000).utf8))
    #expect(log.lineTimes.count == 32_768)
    log.clear()
    #expect(log.lineTimes.isEmpty)
}

@Test("A real PTY accepts input exclusively for its run and closes on child exit")
func sendsTerminalInput() async throws {
    let rule = ServiceRule(
        name: "Prompt",
        command: #"[[ -t 0 && -t 1 ]] || exit 1; print ready; read -t 4 reply; print "answer=$reply""#,
        kind: .job, interactive: true
    )
    let supervisor = ServiceSupervisor()
    let project = ProjectDefinition(name: "Fixture", rootPath: FileManager.default.temporaryDirectory.path)
    let key = ServiceRunKey(projectID: project.id, serviceID: rule.id)
    let started = try await supervisor.start(project: project, rule: rule)
    let session = try #require(started.session)
    _ = try await waitForSnapshot(supervisor, key: key) { $0.output.contains("ready") || !$0.state.isActive }
    #expect(await !supervisor.sendInput("no\n", key: key, session: UUID()))
    #expect(await supervisor.sendInput("yes\n", key: key, session: session))
    let stopped = try await waitForSnapshot(supervisor, key: key) { !$0.state.isActive }
    #expect(stopped.state == .completed)
    #expect(stopped.output.contains("answer=yes"))
    #expect(stopped.session == nil)
    #expect(await !supervisor.sendInput("no\n", key: key, session: session))
}

@Test("PTY forwards Ctrl+C to its foreground process group")
func sendsTerminalInterrupt() async throws {
    let rule = ServiceRule(name: "Interrupt", command: "print ready; exec /bin/sleep 4", interactive: true)
    let supervisor = ServiceSupervisor()
    let project = ProjectDefinition(name: "Fixture", rootPath: FileManager.default.temporaryDirectory.path)
    let key = ServiceRunKey(projectID: project.id, serviceID: rule.id)
    let started = try await supervisor.start(project: project, rule: rule)
    let session = try #require(started.session)
    _ = try await waitForSnapshot(supervisor, key: key) { $0.output.contains("ready") || !$0.state.isActive }
    #expect(await supervisor.sendInput("\u{3}", key: key, session: session))
    let stopped = try await waitForSnapshot(supervisor, key: key) { !$0.state.isActive }
    #expect(stopped.exitSignal == SIGINT)
}
