import DevDockCore
import Foundation

struct GitHubUpdateClient: Sendable {
    private let session: URLSession

    init(session: URLSession = URLSession(configuration: .ephemeral)) {
        self.session = session
    }

    func latest(for repository: ReleaseRepository) async throws -> GitHubRelease? {
        var request = URLRequest(url: repository.latestAPI, timeoutInterval: 20)
        request.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
        request.setValue("2022-11-28", forHTTPHeaderField: "X-GitHub-Api-Version")
        let (data, response) = try await session.data(for: request)
        guard let http = response as? HTTPURLResponse, http.url == repository.latestAPI else {
            throw UpdateIssue.invalidRelease
        }
        if http.statusCode == 404 { return nil }
        guard http.statusCode == 200, data.count <= 1_048_576 else { throw UpdateIssue.invalidRelease }
        return try JSONDecoder().decode(GitHubRelease.self, from: data)
    }

    func download(_ asset: GitHubRelease.Asset, to folder: URL) async throws -> URL {
        let request = URLRequest(url: asset.browserDownloadURL, timeoutInterval: 60)
        let (file, response) = try await session.download(for: request)
        defer { try? FileManager.default.removeItem(at: file) }
        let hosts = ["github.com", "release-assets.githubusercontent.com", "objects.githubusercontent.com"]
        guard let http = response as? HTTPURLResponse, http.statusCode == 200,
              http.url?.scheme == "https", let host = http.url?.host, hosts.contains(host),
              let digest = asset.sha256, try UpdateDigest.verify(file: file, size: asset.size, sha256: digest) else {
            throw UpdateIssue.invalidDownload
        }
        let target = folder.appendingPathComponent("Update.dmg")
        try FileManager.default.moveItem(at: file, to: target)
        return target
    }
}
