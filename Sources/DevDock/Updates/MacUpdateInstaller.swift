import Darwin
import DevDockCore
import Foundation
import Security

struct MacUpdateInstaller: Sendable {
    struct Prepared: Sendable {
        let directory: URL
        let app: URL
        let installed: URL

        func discard() { try? FileManager.default.removeItem(at: directory) }

        func replaceAndRelaunch() throws {
            try swap()
            let helper = Process()
            helper.executableURL = URL(fileURLWithPath: "/bin/sh")
            helper.arguments = ["-c", """
                remaining=80
                while /bin/kill -0 "$1" 2>/dev/null; do
                    [ "$remaining" -gt 0 ] || exit 1
                    remaining=$((remaining - 1))
                    /bin/sleep 0.25
                done
                if /usr/bin/open "$2"; then /bin/rm -rf -- "$3"; fi
                """, "devdock-relaunch", String(getpid()), installed.path, directory.path]
            helper.standardInput = FileHandle.nullDevice
            helper.standardOutput = FileHandle.nullDevice
            helper.standardError = FileHandle.nullDevice
            do {
                try helper.run()
            } catch {
                try swap()
                throw UpdateIssue.replacementFailed
            }
        }

        private func swap() throws {
            guard renameatx_np(AT_FDCWD, app.path, AT_FDCWD, installed.path, UInt32(RENAME_SWAP)) == 0 else {
                throw UpdateIssue.replacementFailed
            }
        }
    }

    static var canInstall: Bool {
        teamIdentifier() != nil
            && Bundle.main.bundleURL.pathExtension == "app"
            && FileManager.default.isWritableFile(atPath: Bundle.main.bundleURL.deletingLastPathComponent().path)
    }

    nonisolated static func prepare(image: URL, version: ReleaseVersion) throws -> Prepared {
        let installed = Bundle.main.bundleURL
        guard canInstall, let team = teamIdentifier(), let identifier = Bundle.main.bundleIdentifier,
              identifier == "com.dogukan.devdock" else { throw UpdateIssue.untrustedPackage }
        let temporary = try FileManager.default.url(
            for: .itemReplacementDirectory, in: .userDomainMask, appropriateFor: installed, create: true
        )
        do {
            let mount = temporary.appendingPathComponent("mount", isDirectory: true)
            try FileManager.default.createDirectory(at: mount, withIntermediateDirectories: false)
            try run("/usr/bin/hdiutil", ["attach", "-readonly", "-nobrowse", "-noautoopen",
                                        "-mountpoint", mount.path, image.path])
            defer { try? run("/usr/bin/hdiutil", ["detach", mount.path]) }
            let source = mount.appendingPathComponent("DevDock.app", isDirectory: true)
            try verify(source, team: team, identifier: identifier, version: version)
            let staged = temporary.appendingPathComponent("DevDock.app", isDirectory: true)
            try run("/usr/bin/ditto", [source.path, staged.path])
            try verify(staged, team: team, identifier: identifier, version: version)
            try run("/usr/sbin/spctl", ["--assess", "--type", "execute", staged.path])
            return Prepared(directory: temporary, app: staged, installed: installed)
        } catch {
            try? FileManager.default.removeItem(at: temporary)
            throw error
        }
    }

    private static func verify(_ app: URL, team: String, identifier: String, version: ReleaseVersion) throws {
        guard try app.resourceValues(forKeys: [.isSymbolicLinkKey]).isSymbolicLink != true,
              let bundle = Bundle(url: app), bundle.bundleIdentifier == identifier,
              let actual = bundle.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String,
              ReleaseVersion(actual) == version else { throw UpdateIssue.invalidPackage }
        let requirement = """
            anchor apple generic and identifier "\(identifier)" and certificate leaf[subject.OU] = "\(team)"
            and certificate leaf[field.1.2.840.113635.100.6.1.13] exists
            """
        try run("/usr/bin/codesign", ["--verify", "--deep", "--strict", "-R", requirement, app.path])
    }

    private static func teamIdentifier() -> String? {
        var code: SecCode?
        var staticCode: SecStaticCode?
        guard SecCodeCopySelf([], &code) == errSecSuccess, let code,
              SecCodeCopyStaticCode(code, [], &staticCode) == errSecSuccess, let staticCode else { return nil }
        var info: CFDictionary?
        let flags = SecCSFlags(rawValue: kSecCSSigningInformation)
        guard SecCodeCopySigningInformation(staticCode, flags, &info) == errSecSuccess,
              let team = (info as? [String: Any])?[kSecCodeInfoTeamIdentifier as String] as? String,
              team.utf8.count == 10, team.utf8.allSatisfy({ (48...57).contains($0) || (65...90).contains($0) })
        else { return nil }
        return team
    }

    private static func run(_ executable: String, _ arguments: [String]) throws {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: executable)
        process.arguments = arguments
        process.standardOutput = FileHandle.nullDevice
        process.standardError = FileHandle.nullDevice
        try process.run()
        process.waitUntilExit()
        guard process.terminationStatus == 0 else { throw UpdateIssue.untrustedPackage }
    }
}
