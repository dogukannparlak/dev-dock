import DevDockCore
import Foundation
import Testing

@Test("Effective port prefers override over default")
func effectivePortPrefersOverride() {
    var rule = ServiceRule(
        name: "Web",
        command: "npm run dev -- --port {PORT}",
        defaultPort: 3000
    )
    #expect(rule.effectivePort == 3000)
    #expect(rule.resolvedCommand() == "npm run dev -- --port 3000")

    rule.portOverride = 4173
    #expect(rule.effectivePort == 4173)
    #expect(rule.resolvedCommand() == "npm run dev -- --port 4173")
}

@Test("ProjectDefinition decodes minimal legacy JSON safely")
func decodesMinimalJSON() throws {
    let json = """
    {
      "name": "Sample",
      "rootPath": "/tmp/sample"
    }
    """
    let data = Data(json.utf8)
    let project = try JSONDecoder().decode(ProjectDefinition.self, from: data)
    #expect(project.name == "Sample")
    #expect(project.rootPath == "/tmp/sample")
    #expect(project.services.isEmpty)
    #expect(project.tags.isEmpty)
}

@Test("ProjectDefinition supports renaming, service deletion, reordering, and JSON round-trip")
func projectMutationsAndPersistence() throws {
    let api = ServiceRule(name: "API", command: "npm run api", defaultPort: 4000)
    let web = ServiceRule(name: "Web", command: "npm run web", defaultPort: 3000)
    let worker = ServiceRule(name: "Worker", command: "npm run worker")
    var project = ProjectDefinition(name: "Demo", rootPath: "/tmp/demo", services: [api, web, worker])

    let blankRename = project.rename(to: "   ")
    #expect(!blankRename)
    let validRename = project.rename(to: "  Demo App  ")
    #expect(validRename)
    #expect(project.name == "Demo App")

    let invalidMove = project.moveService(id: api.id, offset: -1)
    #expect(!invalidMove)
    let moveUp = project.moveService(id: web.id, offset: -1)
    #expect(moveUp)
    #expect(project.services.map(\.id) == [web.id, api.id, worker.id])

    let moveDown = project.moveService(id: api.id, offset: 1)
    #expect(moveDown)
    #expect(project.services.map(\.id) == [web.id, worker.id, api.id])

    let removed = project.removeService(id: worker.id)
    #expect(removed)
    let removedAgain = project.removeService(id: worker.id)
    #expect(!removedAgain)
    #expect(project.services.map(\.id) == [web.id, api.id])

    let data = try JSONEncoder().encode(project)
    let decoded = try JSONDecoder().decode(ProjectDefinition.self, from: data)
    #expect(decoded.name == "Demo App")
    #expect(decoded.services.map(\.id) == [web.id, api.id])
}
