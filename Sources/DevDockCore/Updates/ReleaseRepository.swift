import Foundation

public struct ReleaseRepository: Equatable, Sendable {
    public let slug: String

    public init?(_ slug: String) {
        let parts = slug.split(separator: "/", omittingEmptySubsequences: false)
        guard parts.count == 2, parts.allSatisfy({ part in
            !part.isEmpty && part != "." && part != ".." && part.utf8.count <= 100 && part.utf8.allSatisfy {
                (48...57).contains($0) || (65...90).contains($0) || (97...122).contains($0)
                    || $0 == 45 || $0 == 46 || $0 == 95
            }
        }) else { return nil }
        self.slug = slug
    }

    public var page: URL {
        URL(string: "https://github.com")!.appendingPathComponent(slug).appendingPathComponent("releases")
    }

    public var latestAPI: URL {
        URL(string: "https://api.github.com")!.appendingPathComponent("repos")
            .appendingPathComponent(slug).appendingPathComponent("releases/latest")
    }
}
