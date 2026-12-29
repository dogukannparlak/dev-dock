import AppKit
import DevDockCore
import UniformTypeIdentifiers

@MainActor
enum ManifestFiles {
    static func selectImport() throws -> (ProjectManifest, URL)? {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = false
        panel.allowedContentTypes = [.json]
        panel.resolvesAliases = false
        guard panel.runModal() == .OK, let url = panel.url else { return nil }
        guard try url.resourceValues(forKeys: [.isRegularFileKey]).isRegularFile == true else {
            throw ManifestError.invalidFile
        }
        let file = try FileHandle(forReadingFrom: url)
        defer { try? file.close() }
        let data = try file.read(upToCount: ProjectManifest.maximumBytes + 1) ?? Data()
        return (try ProjectManifest.decode(data), url.deletingLastPathComponent())
    }

    static func save(_ data: Data, in directory: URL) throws -> Bool {
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.json]
        panel.directoryURL = directory
        panel.nameFieldStringValue = "devdock.json"
        guard panel.runModal() == .OK, let url = panel.url else { return false }
        try data.write(to: url, options: .atomic)
        return true
    }

    static func message(_ error: Error) -> String {
        switch error {
        case ManifestError.invalidFile: L10n.text("Invalid manifest or unsupported fields.")
        case ManifestError.unsupportedVersion: L10n.text("Unsupported manifest version.")
        case ManifestError.fileTooLarge: L10n.text("The manifest exceeds 1 MiB.")
        case ManifestError.invalidProjectName: L10n.text("Enter a valid project name in the manifest.")
        case ManifestError.invalidService(let row): L10n.text("Invalid service in row") + " " + String(row)
        case ManifestError.duplicateService(let row):
            L10n.text("Conflicting service identity in row") + " " + String(row)
        case ManifestError.containsLocalValue:
            L10n.text("Export blocked because a field contains a local environment value.")
        case is LaunchError: L10n.error(error)
        default: L10n.text("The manifest could not be read or written.")
        }
    }
}
