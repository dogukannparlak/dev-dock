enum UpdateIssue: Error {
    case invalidRelease
    case invalidDownload
    case invalidPackage
    case untrustedPackage
    case replacementFailed
}
