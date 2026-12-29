import Foundation

public struct WorkspaceScan: Sendable {
    public private(set) var discoveries: [ProjectDiscovery] = []
    public private(set) var unreadable: [URL] = []

    public init(roots: [URL], excluding tracked: [String]) {
        let manager = FileManager.default
        var seen = Set(tracked.map { URL(fileURLWithPath: $0).standardizedFileURL.resolvingSymlinksInPath().path })
        let keys: Set<URLResourceKey> = [.isDirectoryKey, .isSymbolicLinkKey]
        for root in roots {
            guard let children = try? manager.contentsOfDirectory(
                at: root, includingPropertiesForKeys: Array(keys), options: [.skipsHiddenFiles]
            ) else {
                unreadable.append(root)
                continue
            }
            for child in children.sorted(by: { $0.path.localizedStandardCompare($1.path) == .orderedAscending }) {
                guard !Task.isCancelled else { return }
                guard let info = try? child.resourceValues(forKeys: keys),
                      info.isDirectory == true, info.isSymbolicLink == false else { continue }
                let directory = child.standardizedFileURL.resolvingSymlinksInPath()
                guard seen.insert(directory.path).inserted,
                      ProjectDiscovery.markers.contains(where: {
                          manager.fileExists(atPath: directory.appendingPathComponent($0).path)
                      }) else { continue }
                discoveries.append(ProjectDiscovery(root: directory))
            }
        }
    }
}
