import Foundation

public struct ManagedManifestDirectory: Sendable {
    public enum LocationError: Error, Equatable, Sendable {
        case unboundManifest
        case missingManifest
    }

    private let directory: URL

    public init(directory: URL) {
        self.directory = directory.standardizedFileURL.resolvingSymlinksInPath()
    }

    public func file(for projectID: UUID) -> URL {
        directory.appendingPathComponent(projectID.uuidString, isDirectory: true)
            .appendingPathComponent("devdock.json")
    }

    public func project(for file: URL, projects: [ProjectDefinition]) throws -> ProjectDefinition? {
        let selected = file.standardizedFileURL
        let resolved = selected.resolvingSymlinksInPath()
        let lexical = selected.pathComponents.starts(with: directory.pathComponents)
        guard lexical || resolved.pathComponents.starts(with: directory.pathComponents) else { return nil }
        guard let project = projects.first(where: { self.file(for: $0.id).path == resolved.path }),
              selected.deletingLastPathComponent().resolvingSymlinksInPath().path
                == self.file(for: project.id).deletingLastPathComponent().path,
              selected.lastPathComponent == "devdock.json",
              try selected.resourceValues(forKeys: [.isSymbolicLinkKey]).isSymbolicLink != true else {
            throw LocationError.unboundManifest
        }
        return project
    }

    public func existingFile(for projectID: UUID) throws -> URL? {
        let url = file(for: projectID)
        guard url.deletingLastPathComponent().resolvingSymlinksInPath().path
                == url.deletingLastPathComponent().path else { throw LocationError.unboundManifest }
        do {
            let values = try url.resourceValues(forKeys: [.isRegularFileKey, .isSymbolicLinkKey])
            guard values.isRegularFile == true, values.isSymbolicLink != true else {
                throw LocationError.unboundManifest
            }
            return url
        } catch let error as NSError
            where error.domain == NSCocoaErrorDomain
                && [NSFileNoSuchFileError, NSFileReadNoSuchFileError].contains(error.code) {
            return nil
        }
    }

    public func create(_ data: Data, for projectID: UUID) throws -> URL {
        let url = file(for: projectID)
        let parent = url.deletingLastPathComponent()
        guard try existingFile(for: projectID) == nil else { throw CocoaError(.fileWriteFileExists) }
        try FileManager.default.createDirectory(at: parent, withIntermediateDirectories: true)
        guard parent.resolvingSymlinksInPath().path == parent.path else { throw LocationError.unboundManifest }
        // Geçici dosyadan bağlantı oluşturmak, yarım yazımı ve mevcut dosyanın ezilmesini önler.
        let temporary = parent.appendingPathComponent(UUID().uuidString)
        try data.write(to: temporary, options: .withoutOverwriting)
        defer { try? FileManager.default.removeItem(at: temporary) }
        try FileManager.default.linkItem(at: temporary, to: url)
        return url
    }
}
