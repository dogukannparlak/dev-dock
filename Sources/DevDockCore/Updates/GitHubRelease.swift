import Foundation

public struct GitHubRelease: Codable, Sendable {
    public struct Asset: Codable, Sendable {
        public let name: String
        public let browserDownloadURL: URL
        public let size: Int
        public let digest: String?

        enum CodingKeys: String, CodingKey {
            case name, size, digest
            case browserDownloadURL = "browser_download_url"
        }

        public var sha256: String? {
            guard let digest, digest.hasPrefix("sha256:") else { return nil }
            let value = digest.dropFirst(7).lowercased()
            return value.utf8.count == 64 && value.utf8.allSatisfy {
                (48...57).contains($0) || (97...102).contains($0)
            } ? value : nil
        }
    }

    public let tag: String
    public let draft: Bool
    public let prerelease: Bool
    public let assets: [Asset]

    enum CodingKeys: String, CodingKey {
        case tag = "tag_name"
        case draft, prerelease, assets
    }

    public func updateAsset(repository: ReleaseRepository, architecture: String) -> Asset? {
        guard !draft, !prerelease, let version = ReleaseVersion(tag) else { return nil }
        let filename = "DevDock-\(version)-macos-\(architecture).dmg"
        let url = repository.page.appendingPathComponent("download").appendingPathComponent(tag)
            .appendingPathComponent(filename)
        return assets.first {
            $0.name == filename && $0.browserDownloadURL == url && $0.sha256 != nil
                && (1...314_572_800).contains($0.size)
        }
    }
}
