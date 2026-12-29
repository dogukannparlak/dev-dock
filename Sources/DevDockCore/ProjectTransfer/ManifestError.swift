public enum ManifestError: Error, Equatable, Sendable {
    case invalidFile
    case unsupportedVersion
    case fileTooLarge
    case invalidProjectName
    case invalidService(Int)
    case duplicateService(Int)
    case containsLocalValue
}
