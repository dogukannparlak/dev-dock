import DevDockCore
import Foundation

struct WorkspaceStore {
    private let file: URL

    init() {
        file = URL.applicationSupportDirectory
            .appendingPathComponent("DevDock", isDirectory: true)
            .appendingPathComponent("projects.json")
    }

    func load() throws -> [ProjectDefinition] {
        do {
            return try JSONDecoder().decode([ProjectDefinition].self, from: Data(contentsOf: file))
        } catch let error as NSError
            where error.domain == NSCocoaErrorDomain && error.code == NSFileReadNoSuchFileError {
            return []
        }
    }

    func save(_ projects: [ProjectDefinition]) throws {
        try FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        try encoder.encode(projects).write(to: file, options: .atomic)
    }
}
