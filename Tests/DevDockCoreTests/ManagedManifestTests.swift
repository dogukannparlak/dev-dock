import DevDockCore
import Foundation
import Testing

@Test("Managed JSON resolves to the registered root and only runs after an explicit start")
func managedManifestUsesProjectRoot() async throws {
    let fixture = try makeFixtureDirectory()
    defer { try? FileManager.default.removeItem(at: fixture) }
    let root = fixture.appendingPathComponent("repo", isDirectory: true).resolvingSymlinksInPath()
    try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
    let directory = ManagedManifestDirectory(directory: fixture.appendingPathComponent("Manifests"))
    let project = ProjectDefinition(name: "Project", rootPath: root.path)
    let contents = Data("""
    {"schemaVersion":1,"name":"Project","services":[
      {"name":"Fixture","kind":"job","command":"touch ran-from-project"}
    ]}
    """.utf8)
    let file = try directory.create(contents, for: project.id)
    let linked = try #require(try directory.project(for: file, projects: [project]))
    let manifest = try ProjectManifest.decode(Data(contentsOf: file))
    let plan = try ProjectImportPlan(manifest: manifest, root: URL(fileURLWithPath: linked.rootPath), existing: linked)
    let service = try #require(plan.project.services.first)
    let marker = root.appendingPathComponent("ran-from-project")
    #expect(plan.project.id == project.id)
    #expect(!FileManager.default.fileExists(atPath: marker.path))
    let supervisor = ServiceSupervisor()
    #expect(await supervisor.activeKeys().isEmpty)
    try await supervisor.start(project: plan.project, rule: service)
    let key = ServiceRunKey(projectID: plan.project.id, serviceID: service.id)
    let result = try await waitForSnapshot(supervisor, key: key) { !$0.state.isActive }
    #expect(result.state == .completed)
    #expect(FileManager.default.fileExists(atPath: marker.path))
    #expect(!FileManager.default.fileExists(atPath: file.deletingLastPathComponent()
        .appendingPathComponent("ran-from-project").path))
}

@Test("Managed exports keep edits and reject files without a registered project")
func managedManifestPreservesEdits() throws {
    let fixture = try makeFixtureDirectory()
    defer { try? FileManager.default.removeItem(at: fixture) }
    let directory = ManagedManifestDirectory(directory: fixture.appendingPathComponent("Manifests"))
    let id = UUID()
    #expect(try directory.existingFile(for: id) == nil)
    let edited = Data("edited by agent".utf8)
    let path = try directory.create(edited, for: id)
    #expect(throws: CocoaError(.fileWriteFileExists)) {
        try directory.create(Data(), for: id)
    }
    #expect(try Data(contentsOf: path) == edited)
    #expect(throws: ManagedManifestDirectory.LocationError.unboundManifest) {
        try directory.project(for: path, projects: [])
    }
    #expect(try directory.project(for: fixture.appendingPathComponent("devdock.json"), projects: []) == nil)
}
