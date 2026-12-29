import AppKit
import DevDockCore
import Foundation
import Observation

@MainActor @Observable
final class UpdateController {
    enum Status: Equatable {
        case idle
        case checking
        case upToDate(String)
        case available(version: String, asset: GitHubRelease.Asset?, page: URL)
        case installing(String)
        case failed(String)
    }

    private(set) var status: Status = .idle
    private let client = GitHubUpdateClient()
    private let repository = ReleaseRepository("dogukannparlak/dev-dock")

    var currentVersionText: String {
        (Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String) ?? "0.1.0"
    }

    var canInstallInPlace: Bool {
        MacUpdateInstaller.canInstall
    }

    var releasesURL: URL? {
        repository?.page
    }

    func checkForUpdates() async {
        guard let repository else {
            status = .failed(L10n.text("Could not check for updates."))
            return
        }
        status = .checking
        do {
            guard let release = try await client.latest(for: repository),
                  let latest = ReleaseVersion(release.tag) else {
                status = .upToDate(currentVersionText)
                return
            }
            if let current = ReleaseVersion(currentVersionText), latest <= current {
                status = .upToDate(currentVersionText)
                return
            }
            #if arch(arm64)
            let arch = "arm64"
            #else
            let arch = "x86_64"
            #endif
            let asset = release.updateAsset(repository: repository, architecture: arch)
            status = .available(version: latest.description, asset: asset, page: repository.page)
        } catch {
            status = .failed(errorMessage(for: error))
        }
    }

    func installAvailable(using model: WorkspaceModel) async {
        guard case .available(let versionText, let asset?, _) = status,
              let version = ReleaseVersion(versionText) else { return }
        status = .installing(versionText)
        let staging = FileManager.default.temporaryDirectory
            .appendingPathComponent("devdock-update-\(UUID().uuidString)", isDirectory: true)
        do {
            try FileManager.default.createDirectory(at: staging, withIntermediateDirectories: true)
            defer { try? FileManager.default.removeItem(at: staging) }
            let dmg = try await client.download(asset, to: staging)
            let prepared = try await Task.detached(priority: .userInitiated) {
                try MacUpdateInstaller.prepare(image: dmg, version: version)
            }.value
            guard await model.prepareToQuit() else {
                prepared.discard()
                status = .failed(L10n.text("Stop active services before installing the update."))
                return
            }
            try prepared.replaceAndRelaunch()
            NSApp.terminate(nil)
        } catch {
            status = .failed(errorMessage(for: error))
        }
    }

    private func errorMessage(for error: Error) -> String {
        switch error {
        case UpdateIssue.invalidRelease:
            return L10n.text("Release metadata could not be verified.")
        case UpdateIssue.invalidDownload:
            return L10n.text("Downloaded update failed verification.")
        case UpdateIssue.invalidPackage, UpdateIssue.untrustedPackage:
            return L10n.text("Update package signature could not be verified.")
        case UpdateIssue.replacementFailed:
            return L10n.text("Could not replace the installed application.")
        default:
            return L10n.text("Could not check for updates.")
        }
    }
}

extension GitHubRelease.Asset: Equatable {
    public static func == (lhs: GitHubRelease.Asset, rhs: GitHubRelease.Asset) -> Bool {
        lhs.name == rhs.name && lhs.browserDownloadURL == rhs.browserDownloadURL
            && lhs.size == rhs.size && lhs.digest == rhs.digest
    }
}
