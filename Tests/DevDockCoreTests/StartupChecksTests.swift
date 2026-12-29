@testable import DevDockCore
import Foundation
import Testing

@Test("Browser templates follow the verified run port and disappear on lost ownership")
func browserTemplate() {
    let rule = ServiceRule(name: "Web", command: "serve", defaultPort: 3000,
                           browserTemplate: "https://localhost:{PORT}/test")
    var snapshot = ServiceSnapshot(state: .running(pid: 33, port: 8080), requestedPort: 8080)
    #expect(rule.browserURL(for: snapshot) == nil)
    snapshot.listeners = [PortListener(pid: 33, command: "serve", address: "*:8080", port: 8080, identity: nil)]
    #expect(rule.browserURL(for: snapshot)?.absoluteString == "https://localhost:8080/test")
    snapshot.state = .stopping
    #expect(rule.browserURL(for: snapshot) == nil)
}

@Test("Invalid URL schemes, credentials and nonlocal probe paths fail validation")
func invalidTemplates() {
    var rule = ServiceRule(name: "Web", command: "serve", browserTemplate: "file:///tmp/test")
    #expect(!rule.validChecks(port: 80))
    rule.browserTemplate = "http://user:password@localhost"
    #expect(!rule.validChecks(port: 80))
    rule.browserTemplate = "http://localhost:{PORT}"
    #expect(!rule.validChecks(port: nil))
    rule.readinessPath = "//example.com/"
    #expect(!rule.validChecks(port: 80))
}

@Test("Manifest and workspace preserve terminal and startup options")
func startupOptionsRoundTrip() throws {
    let root = FileManager.default.temporaryDirectory
    let rule = ServiceRule(name: "Web", command: "serve", defaultPort: 4000,
                           browserTemplate: "http://localhost:{PORT}/home",
                           readinessPath: "/health", readinessLog: "ready", interactive: true)
    let project = ProjectDefinition(name: "Web", rootPath: root.path, services: [rule])
    let manifest = try ProjectManifest.decode(ProjectManifest.export(project))
    let plan = try ProjectImportPlan(manifest: manifest, root: root, existing: project)
    #expect(!plan.hasChanges)
    #expect(try JSONDecoder().decode(ServiceRule.self, from: JSONEncoder().encode(rule)) == rule)
}

@Test("Both a log marker and a successful HTTP response gate startup")
func combinedReadiness() async throws {
    let project = ProjectDefinition(name: "Fixture", rootPath: FileManager.default.temporaryDirectory.path)
    let supervisor = ServiceSupervisor()
    let port = try await supervisor.nextFreePort(after: 47_300)
    let command = """
    print ready
    exec /usr/bin/python3 -c 'from http.server import BaseHTTPRequestHandler, HTTPServer
    class Handler(BaseHTTPRequestHandler):
        def do_GET(self):
            self.send_response(204 if self.path == "/health" else 404)
            self.end_headers()
    HTTPServer(("127.0.0.1", {PORT}), Handler).serve_forever()'
    """
    let rule = ServiceRule(name: "Probe", command: command, defaultPort: port, startupTimeout: 6,
                           readinessPath: "/health", readinessLog: "ready")
    let key = ServiceRunKey(projectID: project.id, serviceID: rule.id)
    let initial = try await supervisor.start(project: project, rule: rule)
    #expect(initial.state == .starting)
    do {
        let ready = try await waitForSnapshot(supervisor, key: key) { $0.state != .starting }
        #expect(rule.browserURL(for: ready)?.port == port)
        #expect(ready.output.contains("GET /health"))
    } catch {
        try await supervisor.stop(key)
        _ = try await waitForSnapshot(supervisor, key: key) { !$0.state.isActive }
        throw error
    }
    try await supervisor.stop(key)
    _ = try await waitForSnapshot(supervisor, key: key) { !$0.state.isActive }
}

@Test("A worker with a missing log marker times out")
func workerReadiness() async throws {
    let project = ProjectDefinition(name: "Fixture", rootPath: FileManager.default.temporaryDirectory.path)
    let supervisor = ServiceSupervisor()
    let rule = ServiceRule(name: "Worker", command: "/bin/sleep 5", startupTimeout: 1, readinessLog: "ready")
    let key = ServiceRunKey(projectID: project.id, serviceID: rule.id)
    let initial = try await supervisor.start(project: project, rule: rule)
    #expect(initial.state == .starting)
    let final = try await waitForSnapshot(supervisor, key: key) { !$0.state.isActive }
    #expect(final.error == .startupTimedOut)
}

@Test("OutputDiagnostic detects Docker daemon, refused dependency port, and missing modules")
func outputDiagnosticsDetectCommonFailures() {
    let docker = "failed to connect to the docker API at unix:///Users/u/.orbstack/run/docker.sock"
    #expect(OutputDiagnostic.detect(in: docker) == .dockerDaemonUnavailable)

    let db = "connection to server at \"127.0.0.1\", port 5433 failed: Connection refused"
    #expect(OutputDiagnostic.detect(in: db) == .connectionRefused(":5433"))

    let missing = "ModuleNotFoundError: No module named 'fastapi'"
    #expect(OutputDiagnostic.detect(in: missing) == .missingDependency)

    let flaskMissing = "/usr/bin/python3: No module named flask"
    #expect(OutputDiagnostic.detect(in: flaskMissing) == .missingDependency)

    let pgvector = #"asyncpg.exceptions.UndefinedFileError: could not access file "$libdir/vector": No such file"#
    #expect(OutputDiagnostic.detect(in: pgvector) == .missingDatabaseExtension("pgvector"))

    #expect(OutputDiagnostic.detect(in: "Uvicorn running on https://127.0.0.1:8000") == nil)
}
