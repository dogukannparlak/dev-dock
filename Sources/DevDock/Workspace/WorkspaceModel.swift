import AppKit
import DevDockCore
import Foundation
import Observation

@MainActor @Observable
final class WorkspaceModel {
    private(set) var projects: [ProjectDefinition] = []
    private(set) var snapshots: [ServiceRunKey: ServiceSnapshot] = [:]
    var showPorts = false
    let shortcut = PortShortcut.shared
    var showPalette = false
    var selectedProject: UUID?
    var favorites = Set(UserDefaults.standard.stringArray(forKey: "favorites") ?? []) {
        didSet { UserDefaults.standard.set(Array(favorites), forKey: "favorites") }
    }

    var pinnedConsoles: [ServiceRunKey] = []
    var stackProjectID: UUID?
    private(set) var isQuitting = false
    private(set) var isResolvingPort = false
    private var stoppingProjects: Set<UUID> = []
    private var restartingServices: Set<ServiceRunKey> = []
    struct PendingSetup: Identifiable {
        let id = UUID()
        let project: ProjectDefinition
        let missing: [SetupStep]
        let proceed: @MainActor () async -> Void
    }

    var conflict: LaunchRequest.Conflict?
    var pendingSetup: PendingSetup?
    var message: String?
    let supervisor = ServiceSupervisor()
    let ports = PortWatch()
    let discovery = DiscoverySession()
    let updater = UpdateController()
    private(set) var manifestDriftIDs: Set<UUID> = []
    private(set) var projectModifiedDates: [UUID: Date] = [:]
    private let store = WorkspaceStore()
    private var loaded = false
    @ObservationIgnored private var monitorTask: Task<Void, Never>?
    @ObservationIgnored var stackTask: Task<Void, Never>?
    @ObservationIgnored var stackGeneration = UUID()

    init() {
        do {
            projects = try store.load()
            loaded = true
            refreshProjectMetadata()
        } catch {
            message = L10n.text("Saved projects could not be read. The file was left intact.")
        }
        monitorTask = Task { [weak self, supervisor] in
            while !Task.isCancelled {
                let scan = self?.ports.shouldScan(snapshots: self?.snapshots ?? [:]) == true
                let next = await supervisor.refresh(scanPorts: scan)
                if let self, ports.needsInventory {
                    await ports.refresh(supervisor, projects: projects)
                }
                guard self != nil else { return }
                if self?.snapshots != next { self?.snapshots = next }
                try? await Task.sleep(for: .milliseconds(350))
            }
        }
    }

    func snapshot(project: ProjectDefinition, rule: ServiceRule) -> ServiceSnapshot {
        snapshots[key(project: project, rule: rule)] ?? ServiceSnapshot()
    }

    func saveDiscoveries(_ candidates: [ProjectDefinition]) -> Bool {
        guard !candidates.isEmpty else { return false }
        var known = Set(projects.map { canonicalRoot($0).path })
        for project in candidates {
            let root = canonicalRoot(project)
            guard root.path == project.rootPath, known.insert(root.path).inserted,
                  (try? root.resourceValues(forKeys: [.isDirectoryKey]))?.isDirectory == true else {
                message = L10n.text("The project changed. Open the import preview again.")
                return false
            }
        }
        return save(projects + candidates)
    }

    func saveRule(_ rule: ServiceRule, projectID: UUID) -> Bool {
        guard let index = projects.firstIndex(where: { $0.id == projectID }) else { return false }
        var updated = projects
        if let ruleIndex = updated[index].services.firstIndex(where: { $0.id == rule.id }) {
            updated[index].services[ruleIndex] = rule
        } else {
            updated[index].services.append(rule)
        }
        return save(updated)
    }

    func previewImport(from file: URL) throws -> ProjectImportPlan {
        let linked = try ManifestFiles.managed.project(for: file, projects: projects)
        let root = linked.map(canonicalRoot) ?? file.deletingLastPathComponent()
            .standardizedFileURL.resolvingSymlinksInPath()
        let existing = linked ?? projects.first { canonicalRoot($0) == root }
        return try ProjectImportPlan(manifest: ManifestFiles.read(file), root: root, existing: existing)
    }

    func applyImport(_ plan: ProjectImportPlan) -> Bool {
        guard plan.hasChanges else { return false }
        let index = projects.firstIndex { canonicalRoot($0) == canonicalRoot(plan.project) }
        guard index.map({ projects[$0] }) == plan.original else {
            message = L10n.text("The project changed. Open the import preview again.")
            return false
        }
        if let original = plan.original,
           stackProjectID == original.id || plan.changes.contains(where: { change in
               change.before.map { snapshot(project: original, rule: $0).state.isActive } == true
           }) {
            message = L10n.text("Stop the affected services and stack before importing.")
            return false
        }
        var updated = projects
        if let index { updated[index] = plan.project } else { updated.append(plan.project) }
        return save(updated)
    }

    private func canonicalRoot(_ project: ProjectDefinition) -> URL {
        URL(fileURLWithPath: project.rootPath, isDirectory: true).standardizedFileURL.resolvingSymlinksInPath()
    }

    func refreshSnapshots() async {
        snapshots = await supervisor.refresh()
    }

    func save(_ updated: [ProjectDefinition]) -> Bool {
        guard loaded else { return false }
        do {
            try store.save(updated)
            projects = updated
            refreshProjectMetadata()
            pinnedConsoles.removeAll { key in
                !updated.contains { $0.id == key.projectID && $0.services.contains { $0.id == key.serviceID } }
            }
            return true
        } catch {
            message = L10n.text("Projects could not be saved.")
            return false
        }
    }

    func start(project: ProjectDefinition, rule: ServiceRule, port: Int? = nil, skipSetupCheck: Bool = false) async {
        if !skipSetupCheck && !project.setup.isEmpty {
            let checks = await SetupRunner.checkAll(project: project)
            let missing = checks.filter { !$0.satisfied }.map(\.step)
            if !missing.isEmpty {
                pendingSetup = PendingSetup(project: project, missing: missing) { [weak self] in
                    await self?.start(project: project, rule: rule, port: port, skipSetupCheck: true)
                }
                return
            }
        }
        await launch(LaunchRequest(project: project, rule: rule, port: port))
    }

    private func launch(_ request: LaunchRequest) async {
        guard canStart(projectID: request.project.id), !Task.isCancelled else { return }
        do {
            _ = try await begin(request)
        } catch {
            snapshots = await supervisor.refresh()
            show(error, request: request)
        }
    }

    func canStart(projectID: UUID) -> Bool {
        !isQuitting && !stoppingProjects.contains(projectID)
    }

    func isRestarting(project: ProjectDefinition, rule: ServiceRule) -> Bool {
        restartingServices.contains(key(project: project, rule: rule))
    }

    func begin(_ request: LaunchRequest) async throws -> ServiceSnapshot {
        // Yığın bağımlılıklarında (rules.count > 1) otomatik port değiştirme kapalı kalır;
        // güvenli onay akışı korunur.
        let globalAutoPick = UserDefaults.standard.bool(forKey: "autoSelectNextFreePort")
        let autoPick = request.rules.count == 1
            && (request.rule.autoSelectNextFreePort || globalAutoPick)
        let value = try await supervisor.start(
            project: request.project,
            rule: request.rule,
            port: request.port,
            autoSelectFreePort: autoPick
        )
        snapshots[key(project: request.project, rule: request.rule)] = value
        if request.port == nil,
           let configured = request.rule.effectivePort,
           let chosen = value.requestedPort,
           chosen != configured {
            message = "\(request.rule.name): \(L10n.text("Port occupied, started on")) :\(chosen)"
        }
        return value
    }

    func show(_ error: Error, request: LaunchRequest) {
        if case LaunchError.portOccupied(let occupied) = error, conflict == nil {
            conflict = LaunchRequest.Conflict(request: request, occupied: occupied)
        } else if !(error is CancellationError) {
            message = L10n.error(error)
        }
    }

    func resolve(_ current: LaunchRequest.Conflict, port: Int) {
        guard conflict?.id == current.id else { return }
        var request = current.request
        request.port = port
        conflict = nil
        continueLaunch(request)
    }

    func stopHolder(_ current: LaunchRequest.Conflict) async {
        guard conflict?.id == current.id, !isResolvingPort, !isQuitting else { return }
        isResolvingPort = true
        defer { isResolvingPort = false }
        do {
            let available = try await supervisor.freePort(current.occupied, force: current.force)
            guard conflict?.id == current.id, !isQuitting else { return }
            if available {
                conflict = nil
                continueLaunch(current.request)
            } else {
                conflict?.force = true
            }
        } catch {
            conflict = nil
            message = L10n.error(error)
        }
    }

    private func continueLaunch(_ request: LaunchRequest) {
        if request.rules.count > 1 {
            startStack(request)
        } else {
            Task { await launch(request) }
        }
    }

    func stop(project: ProjectDefinition, rule: ServiceRule) async {
        do {
            try await supervisor.stop(key(project: project, rule: rule))
            snapshots = await supervisor.refresh()
        } catch {
            message = L10n.error(error)
        }
    }

    func restart(project: ProjectDefinition, rule: ServiceRule) async {
        let key = key(project: project, rule: rule)
        guard canStart(projectID: project.id), restartingServices.insert(key).inserted else { return }
        defer { restartingServices.remove(key) }
        let port = snapshot(project: project, rule: rule).requestedPort
        do {
            try await supervisor.stop(key)
            try await waitUntilStopped([key])
            let override = port == rule.effectivePort ? nil : port
            await start(project: project, rule: rule, port: override)
        } catch {
            message = L10n.error(error)
        }
    }

    func clearOutput(project: ProjectDefinition, rule: ServiceRule) async {
        let key = key(project: project, rule: rule)
        await supervisor.clearOutput(key)
        snapshots = await supervisor.refresh()
    }

    func prepareToQuit() async -> Bool {
        isQuitting = true
        await stopAll()
        let active = await supervisor.activeKeys()
        isQuitting = false
        return active.isEmpty
    }

    func key(project: ProjectDefinition, rule: ServiceRule) -> ServiceRunKey {
        ServiceRunKey(projectID: project.id, serviceID: rule.id)
    }
}

extension WorkspaceModel {
    func stopAll(projectID: UUID? = nil) async {
        let all = projectID == nil
        if let projectID, !stoppingProjects.insert(projectID).inserted { return }
        defer { if let projectID { stoppingProjects.remove(projectID) } }
        if all || stackProjectID == projectID { cancelStack() }
        if all || conflict?.request.project.id == projectID { conflict = nil }
        let keys = await supervisor.activeKeys(projectID: projectID)
        for key in keys {
            do {
                try await supervisor.stop(key)
                try await waitUntilStopped([key])
            } catch {
                message = L10n.error(error)
            }
        }
    }

    func waitUntilStopped(_ keys: [ServiceRunKey]) async throws {
        let deadline = ContinuousClock.now.advanced(by: .seconds(6))
        repeat {
            snapshots = await supervisor.refresh()
            if keys.allSatisfy({ snapshots[$0]?.state.isActive != true }) { return }
            try await Task.sleep(for: .milliseconds(200))
        } while ContinuousClock.now < deadline
        throw LaunchError.processStopFailed
    }

    func hasActiveServices(projectID: UUID) -> Bool {
        guard let project = projects.first(where: { $0.id == projectID }) else { return false }
        return stackProjectID == projectID
            || project.services.contains { snapshot(project: project, rule: $0).state.isActive }
    }

    @discardableResult
    func renameProject(id projectID: UUID, name: String) -> Bool {
        guard let index = projects.firstIndex(where: { $0.id == projectID }) else { return false }
        var updated = projects
        guard updated[index].rename(to: name) else { return false }
        return save(updated)
    }

    @discardableResult
    func removeProject(id projectID: UUID, stopActive: Bool = false) async -> Bool {
        guard projects.contains(where: { $0.id == projectID }) else { return false }
        if hasActiveServices(projectID: projectID) {
            guard stopActive else {
                message = L10n.text("Stop active services before removing this project.")
                return false
            }
            await stopAll(projectID: projectID)
            if hasActiveServices(projectID: projectID) {
                return false
            }
        }
        let updated = projects.filter { $0.id != projectID }
        guard save(updated) else { return false }
        favorites.remove(projectID.uuidString)
        return true
    }

    @discardableResult
    func deleteService(projectID: UUID, serviceID: UUID) -> Bool {
        guard let index = projects.firstIndex(where: { $0.id == projectID }),
              let rule = projects[index].services.first(where: { $0.id == serviceID }) else { return false }
        if stackProjectID == projectID || snapshot(project: projects[index], rule: rule).state.isActive {
            message = L10n.text("Stop the service before deleting it.")
            return false
        }
        var updated = projects
        guard updated[index].removeService(id: serviceID) else { return false }
        return save(updated)
    }

    @discardableResult
    func moveService(projectID: UUID, serviceID: UUID, offset: Int) -> Bool {
        guard stackProjectID != projectID,
              let index = projects.firstIndex(where: { $0.id == projectID }) else { return false }
        var updated = projects
        guard updated[index].moveService(id: serviceID, offset: offset) else { return false }
        return save(updated)
    }

    func manifestDriftPlan(for project: ProjectDefinition) -> ProjectImportPlan? {
        let root = URL(fileURLWithPath: project.rootPath, isDirectory: true)
            .standardizedFileURL.resolvingSymlinksInPath()
        let file = root.appendingPathComponent("devdock.json")
        guard FileManager.default.fileExists(atPath: file.path),
              let manifest = try? ManifestFiles.read(file),
              let plan = try? ProjectImportPlan(manifest: manifest, root: root, existing: project),
              plan.hasChanges else { return nil }
        return plan
    }

    func refreshProjectMetadata() {
        var drifts = Set<UUID>()
        var dates: [UUID: Date] = [:]
        for project in projects {
            if manifestDriftPlan(for: project) != nil {
                drifts.insert(project.id)
            }
            dates[project.id] = latestModificationDate(for: project)
        }
        manifestDriftIDs = drifts
        projectModifiedDates = dates
    }

    private func latestModificationDate(for project: ProjectDefinition) -> Date {
        let root = URL(fileURLWithPath: project.rootPath, isDirectory: true)
        let probes = [root, root.appendingPathComponent("devdock.json"), root.appendingPathComponent(".git/index")]
        var newest = Date.distantPast
        for url in probes {
            if let modified = (try? url.resourceValues(forKeys: [.contentModificationDateKey]))?
                .contentModificationDate, modified > newest {
                newest = modified
            }
        }
        return newest
    }

    func projectsSharingPort(_ port: Int, excluding projectID: UUID) -> [String] {
        projects.compactMap { other in
            guard other.id != projectID,
                  other.services.contains(where: { $0.effectivePort == port }) else { return nil }
            return other.name
        }
    }

    func sharedPortSummary(for project: ProjectDefinition) -> [(port: Int, others: [String])] {
        var result: [(Int, [String])] = []
        var seen = Set<Int>()
        for rule in project.services {
            guard let port = rule.effectivePort, seen.insert(port).inserted else { continue }
            let others = projectsSharingPort(port, excluding: project.id)
            if !others.isEmpty { result.append((port, others)) }
        }
        return result
    }

    @discardableResult
    func assignNextFreePort(projectID: UUID, serviceID: UUID) async -> Int? {
        guard let pIndex = projects.firstIndex(where: { $0.id == projectID }),
              let sIndex = projects[pIndex].services.firstIndex(where: { $0.id == serviceID }),
              let currentPort = projects[pIndex].services[sIndex].effectivePort else { return nil }
        let usedDefaults = Set(projects.flatMap { $0.services.compactMap(\.effectivePort) })
        var candidate = currentPort
        while candidate < 65535 {
            guard let free = try? await supervisor.nextFreePort(after: candidate) else { break }
            if !usedDefaults.contains(free) {
                var updated = projects
                updated[pIndex].services[sIndex].defaultPort = free
                updated[pIndex].services[sIndex].portOverride = nil
                if save(updated) {
                    message = "\(updated[pIndex].services[sIndex].name): :\(currentPort) → :\(free)"
                    return free
                }
                return nil
            }
            candidate = free
        }
        message = L10n.error(LaunchError.noFreePort)
        return nil
    }
}
