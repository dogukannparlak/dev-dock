@testable import DevDockCore
import Foundation
import Testing

@Test("Dotenv values stay literal and parse errors expose the line only")
func dotenvLiteralParsing() throws {
    let input = """
    # comment
    EMPTY=
    RAW=$(printf executable) # annotation
    QUOTED=" text # inside "
    RAW=${INHERITED}
    """
    #expect(try DotEnv.parse(input) == ["EMPTY": "", "RAW": "${INHERITED}", "QUOTED": " text # inside "])
    #expect(throws: DotEnv.InvalidLine(line: 2)) {
        try DotEnv.parse("FIRST=yes\nBAD='unterminated\n")
    }
}

@Test("Environment file precedence and port injection reach a real child without disclosing loaded values")
func environmentReachesChild() async throws {
    let root = try makeFixtureDirectory()
    defer { try? FileManager.default.removeItem(at: root) }
    let folder = root.appendingPathComponent("api", isDirectory: true)
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    try "VALUE=root-private\nFILE_ONLY=fixture-private-value\n".write(
        to: root.appendingPathComponent(".env"), atomically: true, encoding: .utf8
    )
    try "VALUE=root-local-private\n".write(
        to: root.appendingPathComponent(".env.local"), atomically: true, encoding: .utf8
    )
    try "VALUE=service-private\n".write(
        to: folder.appendingPathComponent(".env"), atomically: true, encoding: .utf8
    )
    try "VALUE=service-local-private\n".write(
        to: folder.appendingPathComponent(".env.local"), atomically: true, encoding: .utf8
    )
    let project = ProjectDefinition(name: "Fixture", rootPath: root.path)
    var rule = ServiceRule(
        name: "Job", command: #"printf '%s:%s' "$VALUE" "$FILE_ONLY""#,
        relativeWorkingDirectory: "api", kind: .job, loadEnvironmentFiles: true
    )
    let supervisor = ServiceSupervisor()
    let preview = try await supervisor.preview(project: project, rule: rule)
    #expect(preview.entries.first { $0.key == "VALUE" }?.value == "service-local-private")
    rule.environment["VALUE"] = "explicit"
    _ = try await supervisor.start(project: project, rule: rule)
    let key = ServiceRunKey(projectID: project.id, serviceID: rule.id)
    let finished = try await waitForSnapshot(supervisor, key: key) { !$0.state.isActive }
    #expect(finished.state == .completed)
    #expect(finished.output == "explicit:••••••")
    rule.kind = .service
    rule.defaultPort = 45_123
    rule.environment["PORT"] = "8000"
    let withPort = try await supervisor.preview(project: project, rule: rule, port: 45_124)
    #expect(withPort.entries.first { $0.key == "PORT" }?.source == .port)
    #expect(withPort.entries.first { $0.key == "PORT" }?.value == "45124")
    rule.loadEnvironmentFiles = false
    let disabled = try await supervisor.preview(project: project, rule: rule)
    #expect(disabled.entries.first { $0.key == "FILE_ONLY" } == nil)
}

@Test("Redaction handles overlapping secret prefixes and output chunks")
func redactsFragmentedOutput() {
    var log = RedactedLog(values: ["testsecret", "test"])
    log.append(Array("value:te".utf8))
    #expect(log.text == "value:")
    log.append(Array("stse".utf8))
    #expect(log.text == "value:")
    log.append(Array("cret:test".utf8), finished: true)
    #expect(log.text == "value:••••••:••••••")
}
