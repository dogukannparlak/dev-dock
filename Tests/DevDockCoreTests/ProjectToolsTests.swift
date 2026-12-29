import DevDockCore
import Foundation
import Testing

@Test("devdock.json preserves setup and builds sections through import and export")
func manifestPreservesSetupAndBuilds() throws {
    let root = try makeFixtureDirectory()
    defer { try? FileManager.default.removeItem(at: root) }
    let json = """
    {
      "schemaVersion": 1,
      "name": "Demo App",
      "services": [
        { "name": "Web", "command": "python3 -m http.server {PORT}", "port": 8080 }
      ],
      "setup": [
        {
          "name": "Python venv",
          "check": "test -x .venv/bin/python",
          "install": "python3 -m venv .venv"
        }
      ],
      "builds": [
        {
          "name": "Release App",
          "command": "./scripts/install.sh",
          "outputDir": "dist/builds",
          "artifactPattern": "{NAME}-v{VERSION}-{DATE}",
          "installedAppPath": "/Applications/Demo.app",
          "versionFile": "VERSION",
          "keepLatest": 3
        }
      ]
    }
    """
    let manifest = try ProjectManifest.decode(Data(json.utf8))
    let plan = try ProjectImportPlan(manifest: manifest, root: root, existing: nil)
    #expect(plan.project.setup.count == 1)
    #expect(plan.project.setup.first?.name == "Python venv")
    #expect(plan.project.builds.count == 1)
    #expect(plan.project.builds.first?.keepLatest == 3)

    let exported = try ProjectManifest.export(plan.project)
    let roundTripped = try ProjectManifest.decode(exported)
    #expect(roundTripped.setup?.count == 1)
    #expect(roundTripped.builds?.count == 1)
}

@Test("BuildManager resolves version/date artifact names and prunes beyond keepLatest")
func buildManagerNamingAndPruning() throws {
    let root = try makeFixtureDirectory()
    defer { try? FileManager.default.removeItem(at: root) }
    try "1.2.3\n".write(to: root.appendingPathComponent("VERSION"), atomically: true, encoding: .utf8)
    let buildsDir = root.appendingPathComponent("dist/builds", isDirectory: true)
    try FileManager.default.createDirectory(at: buildsDir, withIntermediateDirectories: true)

    let baseDate = Date(timeIntervalSince1970: 1_798_588_800) // 2026-12-30 UTC
    for index in 1...5 {
        let file = buildsDir.appendingPathComponent("Demo-v1.0.\(index).dmg")
        try Data(repeating: 65, count: 1024 * index).write(to: file)
        let stamp = baseDate.addingTimeInterval(Double(index * 60))
        try FileManager.default.setAttributes([.modificationDate: stamp], ofItemAtPath: file.path)
    }

    let rule = BuildRule(
        name: "Release",
        command: "true",
        outputDir: "dist/builds",
        artifactPattern: "{NAME}-v{VERSION}-{DATE}",
        keepLatest: 3
    )
    let project = ProjectDefinition(name: "Demo App", rootPath: root.path, builds: [rule])

    let artifactName = BuildManager.resolvedArtifactName(rule: rule, project: project, date: baseDate)
    #expect(artifactName == "Demo-App-v1.2.3-2026-12-30")

    let before = BuildManager.status(for: rule, project: project)
    #expect(before.artifacts.count == 5)
    #expect(before.staleArtifacts.count == 2)
    #expect(before.reclaimableBytes == 3072)

    let removed = try BuildManager.pruneOldArtifacts(rule: rule, project: project)
    #expect(removed.count == 2)

    let after = BuildManager.status(for: rule, project: project)
    #expect(after.artifacts.count == 3)
    #expect(after.staleArtifacts.isEmpty)
}

@Test("SetupRunner checks satisfied and missing prerequisites")
func setupRunnerChecksSteps() async throws {
    let root = try makeFixtureDirectory()
    defer { try? FileManager.default.removeItem(at: root) }
    try "ok".write(to: root.appendingPathComponent("present.txt"), atomically: true, encoding: .utf8)

    let steps = [
        SetupStep(name: "Present", check: "test -f present.txt", install: "touch present.txt"),
        SetupStep(name: "Missing", check: "test -f missing.txt", install: "touch missing.txt")
    ]
    let project = ProjectDefinition(name: "Setup Fixture", rootPath: root.path, setup: steps)
    let results = await SetupRunner.checkAll(project: project)
    #expect(results.count == 2)
    #expect(results[0].satisfied == true)
    #expect(results[1].satisfied == false)
}
