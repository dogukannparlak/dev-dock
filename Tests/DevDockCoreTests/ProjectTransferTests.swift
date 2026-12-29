import DevDockCore
import Foundation
import Testing

@Test("An agent manifest previews additions and updates while preserving local settings")
func previewsManifestMerge() throws {
    let root = try makeFixtureDirectory()
    defer { try? FileManager.default.removeItem(at: root) }
    let current = ServiceRule(name: "API", command: "old", environment: ["TOKEN": "local-value"])
    let other = ServiceRule(name: "Worker", command: "worker")
    let project = ProjectDefinition(name: "Old", rootPath: root.path, services: [current, other])
    let manifest = try decodeManifest("""
    {"schemaVersion":1,"name":"New","notes":{"en":"Uses local HTTPS on /panel","tr":"Yerel HTTPS /panel kullanır"},"services":[
      {"name":"API","command":"run-api","port":3000},
      {"name":"Build","command":"build","kind":"job"}
    ]}
    """)
    let plan = try ProjectImportPlan(manifest: manifest, root: root, existing: project)
    #expect(plan.original == project)
    #expect(plan.project.id == project.id)
    #expect(plan.project.name == "New")
    #expect(plan.project.notes?.text(for: "en") == "Uses local HTTPS on /panel")
    #expect(plan.project.notes?.text(for: "tr") == "Yerel HTTPS /panel kullanır")
    #expect(plan.project.services.map(\.name) == ["API", "Build", "Worker"])
    #expect(plan.project.services[0].id == current.id)
    #expect(plan.project.services[0].environment == current.environment)
    #expect(plan.changes.count == 2)
    #expect(plan.changes[0].before == current)
    #expect(plan.changes[1].before == nil)
    let refreshed = try ProjectImportPlan(manifest: manifest, root: root, existing: plan.project)
    #expect(!refreshed.hasChanges)
}

@Test("Export uses portable fields and blocks known local values in command text")
func exportsPortableManifest() throws {
    let root = try makeFixtureDirectory()
    defer { try? FileManager.default.removeItem(at: root) }
    try "API_TOKEN=fixture-env-secret\n".write(
        to: root.appendingPathComponent(".env"), atomically: true, encoding: .utf8
    )
    var rule = ServiceRule(name: "API", command: "run-api", defaultPort: 3000, portOverride: 3100,
                           environment: ["TOKEN": "fixture-config-secret"], loadEnvironmentFiles: true)
    var project = ProjectDefinition(name: "API project", rootPath: root.path, services: [rule])
    let data = try ProjectManifest.export(project)
    let serialized = try #require(String(data: data, encoding: .utf8))
    for excluded in [root.path, "fixture-env-secret", "fixture-config-secret", "portOverride", "environment"] {
        #expect(!serialized.contains(excluded))
    }
    let imported = try ProjectManifest.decode(data)
    #expect(imported.services[0].port == 3000)
    #expect(imported.services[0].loadEnvironmentFiles == true)
    let plan = try ProjectImportPlan(manifest: imported, root: root, existing: project)
    #expect(!plan.hasChanges)
    rule.command = "print fixture-env-secret"
    project.services = [rule]
    #expect(throws: ManifestError.containsLocalValue) { try ProjectManifest.export(project) }
}

@Test("Manifest validation rejects private fields, unsafe paths and duplicate identities")
func rejectsInvalidManifests() throws {
    let root = try makeFixtureDirectory()
    defer { try? FileManager.default.removeItem(at: root) }
    #expect(throws: ManifestError.invalidFile) {
        try decodeManifest("""
        {"schemaVersion":1,"name":"P","services":[{"name":"A","command":"a","environment":{}}]}
        """)
    }
    let unsafe = try decodeManifest("""
    {"schemaVersion":1,"name":"P","services":[{"name":"A","command":"a","workingDirectory":".."}]}
    """)
    #expect(throws: ManifestError.invalidService(1)) {
        try ProjectImportPlan(manifest: unsafe, root: root, existing: nil)
    }
    let duplicate = try decodeManifest("""
    {"schemaVersion":1,"name":"P","services":[{"name":"A","command":"a"},{"name":"A","command":"b"}]}
    """)
    #expect(throws: ManifestError.duplicateService(2)) {
        try ProjectImportPlan(manifest: duplicate, root: root, existing: nil)
    }
}

private func decodeManifest(_ json: String) throws -> ProjectManifest {
    try ProjectManifest.decode(Data(json.utf8))
}
