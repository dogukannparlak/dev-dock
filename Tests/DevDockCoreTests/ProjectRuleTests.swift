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
