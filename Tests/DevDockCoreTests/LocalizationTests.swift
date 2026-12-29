import Foundation
import Testing

@Test("English and Turkish have matching, nonempty translations for the app")
func translationParity() throws {
    let app = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        .appending(path: "Sources/DevDock")
    func translations(_ language: String) throws -> [String: String] {
        let url = app.appending(path: "Resources/\(language).lproj/Localizable.strings")
        let data = try Data(contentsOf: url)
        let fields = try PropertyListSerialization.propertyList(from: data, format: nil)
        return try #require(fields as? [String: String])
    }
    let english = try translations("en")
    let turkish = try translations("tr")
    #expect(!english.isEmpty)
    #expect(english.keys == turkish.keys)
    #expect(!english.values.contains(""))
    #expect(!turkish.values.contains(""))
    for folder in ["Views", "Workspace"] {
        let files = try FileManager.default.contentsOfDirectory(at: app.appending(path: folder),
                                                                includingPropertiesForKeys: nil)
        for file in files where file.pathExtension == "swift" {
            let code = try String(contentsOf: file, encoding: .utf8)
            for literal in code.matches(of: /L10n\.text\("([^"]+)"\)/) {
                #expect(english[String(literal.1)] != nil)
            }
        }
    }
}
