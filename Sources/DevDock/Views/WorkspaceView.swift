import AppKit
import DevDockCore
import SwiftUI

struct WorkspaceView: View {
    @Environment(\.openWindow) private var openWindow
    @Environment(\.openSettings) private var openSettings
    @Bindable var model: WorkspaceModel
    @AppStorage("sidebarSort") private var sidebarSort = "nameAsc"
    @AppStorage("showSharedPortBadge") private var showSharedPortBadge = true
    @AppStorage("autoCheckUpdates") private var autoCheckUpdates = true
    @State private var selection: UUID?
    @State private var editedRule: ServiceRule?
    @State private var discovery: DiscoveryRequest?
    @State private var importPlan: ProjectImportPlan?
    @State private var exportDraft: ManifestExportView.Draft?
    @State private var stopProject: ProjectDefinition?
    @State private var renameTarget: ProjectDefinition?
    @State private var renameText = ""
    @State private var removeTarget: ProjectDefinition?
    @State private var sidebarQuery = ""
    @State private var manifestRefreshTick = 0

    private var filteredProjects: [ProjectDefinition] {
        let terms = sidebarQuery.split(separator: " ").map(String.init)
        let matching: [ProjectDefinition]
        if terms.isEmpty {
            matching = model.projects
        } else {
            matching = model.projects.filter { project in
                let fields = [project.name] + project.services.map(\.name)
                return terms.allSatisfy { term in
                    fields.contains { $0.localizedStandardContains(term) }
                }
            }
        }
        return matching.sorted { lhs, rhs in
            let lhsPin = model.favorites.contains(lhs.id.uuidString)
            let rhsPin = model.favorites.contains(rhs.id.uuidString)
            if lhsPin != rhsPin { return lhsPin }
            switch sidebarSort {
            case "nameDesc":
                return lhs.name.localizedStandardCompare(rhs.name) == .orderedDescending
            case "updatedDesc":
                let lDate = model.projectModifiedDates[lhs.id] ?? .distantPast
                let rDate = model.projectModifiedDates[rhs.id] ?? .distantPast
                if lDate != rDate { return lDate > rDate }
                return lhs.name.localizedStandardCompare(rhs.name) == .orderedAscending
            case "updatedAsc":
                let lDate = model.projectModifiedDates[lhs.id] ?? .distantPast
                let rDate = model.projectModifiedDates[rhs.id] ?? .distantPast
                if lDate != rDate { return lDate < rDate }
                return lhs.name.localizedStandardCompare(rhs.name) == .orderedAscending
            case "running":
                let lRun = model.hasActiveServices(projectID: lhs.id)
                let rRun = model.hasActiveServices(projectID: rhs.id)
                if lRun != rRun { return lRun }
                return lhs.name.localizedStandardCompare(rhs.name) == .orderedAscending
            case "port":
                let lPort = lhs.services.compactMap(\.effectivePort).min() ?? Int.max
                let rPort = rhs.services.compactMap(\.effectivePort).min() ?? Int.max
                if lPort != rPort { return lPort < rPort }
                return lhs.name.localizedStandardCompare(rhs.name) == .orderedAscending
            case "custom":
                return false
            default:
                return lhs.name.localizedStandardCompare(rhs.name) == .orderedAscending
            }
        }
    }

    private var hasAvailableUpdate: Bool {
        if case .available = model.updater.status { return true }
        return false
    }

    var body: some View {
        NavigationSplitView {
            List(selection: $selection) {
                ForEach(filteredProjects) { project in
                    ProjectSidebarRow(
                        project: project,
                        model: model,
                        showSharedPortBadge: showSharedPortBadge
                    )
                        .tag(project.id)
                        .contextMenu {
                            Button(L10n.text("Rename Project"), systemImage: "pencil") {
                                beginRename(project)
                            }
                            Divider()
                            Button(L10n.text("Remove Project"), systemImage: "trash", role: .destructive) {
                                removeTarget = project
                            }
                        }
                }
            }
            .searchable(text: $sidebarQuery, placement: .sidebar, prompt: Text(L10n.text("Search projects")))
            .navigationTitle(L10n.text("Projects"))
            .navigationSplitViewColumnWidth(min: 170, ideal: 220)
            .toolbar {
                Button(L10n.text("Ports"), systemImage: "network") { model.showPorts = true }
                    .help(L10n.text("Ports"))
                Button(L10n.text("Actions"), systemImage: "magnifyingglass") { model.showPalette = true }
                    .keyboardShortcut("k")
                    .help("\(L10n.text("Actions")) (⌘K)")
                Menu {
                    sortOption("nameAsc", title: "Name (A–Z)")
                    sortOption("nameDesc", title: "Name (Z–A)")
                    Divider()
                    sortOption("updatedDesc", title: "Updated (Newest first)")
                    sortOption("updatedAsc", title: "Updated (Oldest first)")
                    Divider()
                    sortOption("running", title: "Running first")
                    sortOption("port", title: "Port number")
                    sortOption("custom", title: "Saved order")
                } label: {
                    Label(L10n.text("Sort"), systemImage: "arrow.up.arrow.down")
                }
                .help(L10n.text("Sort"))
                Menu(L10n.text("Add"), systemImage: "plus") {
                    Button(L10n.text("Add Project"), systemImage: "folder.badge.plus", action: addProject)
                    Button(L10n.text("Scan Workspace"), systemImage: "doc.text.magnifyingglass") {
                        discovery = DiscoveryRequest(folder: nil)
                    }
                    Button(L10n.text("Import JSON"), systemImage: "square.and.arrow.down", action: importManifest)
                }
                .help(L10n.text("Add"))
                Button(
                    L10n.text(hasAvailableUpdate ? "Update available" : "Settings"),
                    systemImage: hasAvailableUpdate ? "arrow.down.circle.fill" : "gearshape"
                ) {
                    openSettings()
                }
                .foregroundStyle(hasAvailableUpdate ? .blue : .primary)
                .help(L10n.text(hasAvailableUpdate ? "Update available" : "Settings") + " (⌘,)")
            }
        } detail: {
            if let project = model.projects.first(where: { $0.id == selection }) {
                projectDetail(project)
                    .id(project.id)
                    .sheet(item: $editedRule) { rule in
                        RuleEditor(rule: rule, project: project, model: model)
                    }
            } else {
                ContentUnavailableView {
                    Label(L10n.text("Projects"), systemImage: "folder")
                } actions: {
                    Button(L10n.text("Add Project"), action: addProject)
                }
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            manifestRefreshTick += 1
            model.refreshProjectMetadata()
        }
        .onChange(of: model.selectedProject) { _, project in
            if let project { selection = project }
            model.selectedProject = nil
        }
        .sheet(isPresented: $model.showPorts) { PortListView(model: model) }
        .sheet(isPresented: $model.showPalette) { CommandPalette(model: model) }
        .onAppear {
            if selection == nil { selection = filteredProjects.first?.id }
            model.shortcut.open = { [openWindow, weak workspace = model] in
                openWindow(id: "workspace")
                NSApp.activate(ignoringOtherApps: true)
                workspace?.showPorts = true
            }
            if autoCheckUpdates, model.updater.status == .idle {
                Task { await model.updater.checkForUpdates() }
            }
        }
        .sheet(item: $discovery) { request in
            DiscoveryView(folder: request.folder, tracked: model.projects.map(\.rootPath),
                          session: model.discovery) { projects, closeAfter in
                if model.saveDiscoveries(projects) { selection = projects.first?.id }
                if closeAfter { discovery = nil }
            }
        }
        .safeAreaInset(edge: .bottom) { ConsolePins(model: model) }
        .sheet(item: $importPlan) { plan in
            ManifestImportView(plan: plan) {
                if model.applyImport(plan) { selection = plan.project.id }
                importPlan = nil
            }
        }
        .sheet(item: $exportDraft) { ManifestExportView(draft: $0) }
        .sheet(item: $model.conflict) { _ in
            ConflictView(model: model)
                .interactiveDismissDisabled(model.isResolvingPort)
        }
        .sheet(item: $model.pendingSetup) { pending in
            SetupPromptSheet(pending: pending, model: model)
        }
        .confirmationDialog(
            L10n.text("Stop all managed services?"),
            isPresented: Binding(get: { stopProject != nil }, set: { if !$0 { stopProject = nil } }),
            titleVisibility: .visible, presenting: stopProject
        ) { project in
            Button(L10n.text("Stop All"), role: .destructive) {
                Task { await model.stopAll(projectID: project.id) }
            }
        } message: { project in
            let names = project.services
                .filter { model.snapshot(project: project, rule: $0).state.isActive }
                .map(\.name)
            Text(names.joined(separator: ", "))
        }
        .alert(
            L10n.text("Rename Project"),
            isPresented: Binding(get: { renameTarget != nil }, set: { if !$0 { renameTarget = nil } }),
            presenting: renameTarget
        ) { project in
            TextField(L10n.text("Name"), text: $renameText)
            Button(L10n.text("Cancel"), role: .cancel) {}
            Button(L10n.text("Save")) {
                model.renameProject(id: project.id, name: renameText)
            }
        }
        .confirmationDialog(
            L10n.text("Remove project from DevDock?"),
            isPresented: Binding(get: { removeTarget != nil }, set: { if !$0 { removeTarget = nil } }),
            titleVisibility: .visible, presenting: removeTarget
        ) { project in
            let hasActive = model.hasActiveServices(projectID: project.id)
            Button(L10n.text(hasActive ? "Stop and Remove" : "Remove Project"), role: .destructive) {
                Task {
                    if await model.removeProject(id: project.id, stopActive: hasActive), selection == project.id {
                        selection = model.projects.first?.id
                    }
                }
            }
            Button(L10n.text("Cancel"), role: .cancel) {}
        } message: { project in
            let activeNames = project.services
                .filter { model.snapshot(project: project, rule: $0).state.isActive }
                .map(\.name)
            if activeNames.isEmpty {
                Text(L10n.text("Project files on disk will not be deleted."))
            } else {
                let prefix = L10n.text("Active services will be stopped first:")
                Text(verbatim: "\(prefix) \(activeNames.joined(separator: ", "))")
            }
        }
    }

    private func addProject() {
        guard let root = DiscoveryRequest.chooseFolder() else { return }
        if let existing = model.projects.first(where: {
            URL(fileURLWithPath: $0.rootPath).standardizedFileURL.resolvingSymlinksInPath().path == root.path
        }) {
            selection = existing.id
        } else {
            discovery = DiscoveryRequest(folder: root)
        }
    }

    private func projectDetail(_ project: ProjectDefinition) -> some View {
        let drift = (manifestRefreshTick >= 0) ? model.manifestDriftPlan(for: project) : nil
        return VStack(spacing: 0) {
            if let message = model.message {
                HStack(spacing: 10) {
                    Image(systemName: "info.circle")
                        .foregroundStyle(.secondary)
                    Text(message)
                        .font(.callout)
                        .lineLimit(2)
                    Spacer(minLength: 0)
                    Button(L10n.text("Close"), systemImage: "xmark") {
                        model.message = nil
                    }
                    .buttonStyle(.plain)
                    .labelStyle(.iconOnly)
                    .help(L10n.text("Close"))
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 8)
                .background(.bar)
                .overlay(alignment: .bottom) { Divider() }
            }
            ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                if let drift {
                    ManifestDriftBanner(
                        review: { importPlan = drift },
                        edit: { openProjectManifest(project) }
                    )
                }
                ProjectActions(project: project, model: model)
                Text(project.rootPath)
                    .foregroundStyle(.secondary)
                    .textSelection(.enabled)
                if let notes = project.notes?.text(for: L10n.activeLanguageCode), !notes.isEmpty {
                    HStack(alignment: .top, spacing: 8) {
                        Image(systemName: "note.text")
                            .foregroundStyle(.secondary)
                            .padding(.top, 2)
                        Text(notes)
                            .font(.callout)
                            .foregroundStyle(.primary)
                            .textSelection(.enabled)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .padding(10)
                    .background(.quaternary, in: RoundedRectangle(cornerRadius: 8))
                }
                ForEach(Array(project.services.enumerated()), id: \.element.id) { index, rule in
                    ServiceCard(
                        project: project,
                        rule: rule,
                        model: model,
                        serviceIndex: index,
                        serviceCount: project.services.count
                    ) { editedRule = rule }
                }
                if project.services.isEmpty {
                    Button(L10n.text("Add Service"), systemImage: "plus") { addService() }
                }
                if !project.builds.isEmpty {
                    ProjectBuildsSection(project: project)
                }
            }
            .padding(24)
            .frame(maxWidth: 980)
            .frame(maxWidth: .infinity)
        }
        }
        .navigationTitle(project.name)
        .toolbar {
            ToolbarItemGroup(placement: .primaryAction) {
                HStack(spacing: 10) {
                    if model.stackProjectID == project.id {
                        Button(L10n.text("Cancel Startup")) { model.cancelStack() }
                            .help(L10n.text("Cancel Startup"))
                    } else {
                        Button(L10n.text("Start All"), systemImage: "play.circle") { model.startStack(project: project) }
                            .labelStyle(.titleAndIcon)
                            .help(L10n.text("Start All"))
                            .disabled(project.services.isEmpty || model.stackProjectID != nil || model.conflict != nil
                                      || !model.canStart(projectID: project.id))
                    }
                    Button(L10n.text("Stop All"), systemImage: "stop.circle") { stopProject = project }
                        .labelStyle(.titleAndIcon)
                        .help(L10n.text("Stop All"))
                        .disabled(!project.services.contains { model.snapshot(project: project, rule: $0).state.isActive }
                                  && model.stackProjectID != project.id)
                    Button(L10n.text("Add Service"), systemImage: "plus", action: addService)
                        .labelStyle(.titleAndIcon)
                        .help(L10n.text("Add Service"))
                    Menu(L10n.text("Project Manifest"), systemImage: "doc.text") {
                        Button(L10n.text("Edit devdock.json"), systemImage: "pencil.and.outline") {
                            openProjectManifest(project)
                        }
                        Button(L10n.text("Reload devdock.json"), systemImage: "arrow.clockwise") {
                            reloadProjectManifest(project)
                        }
                        Divider()
                        Button(L10n.text("Export JSON")) { exportManifest(project) }
                        Button(L10n.text("Show Managed Manifest in Finder")) { showManagedManifest(project) }
                        Button(L10n.text("Review Managed Manifest Changes")) { reviewManagedManifest(project) }
                        Divider()
                        Button(L10n.text("Rename Project"), systemImage: "pencil") { beginRename(project) }
                        Button(L10n.text("Remove Project"), systemImage: "trash", role: .destructive) {
                            removeTarget = project
                        }
                    }
                    .help(L10n.text("Project Manifest"))
                }
            }
        }
    }

    private func sortOption(_ id: String, title: String) -> some View {
        Button {
            sidebarSort = id
        } label: {
            if sidebarSort == id {
                Label(L10n.text(title), systemImage: "checkmark")
            } else {
                Text(L10n.text(title))
            }
        }
    }

    private func beginRename(_ project: ProjectDefinition) {
        renameText = project.name
        renameTarget = project
    }

    private func addService() {
        editedRule = ServiceRule(name: "", command: "")
    }
}

private extension WorkspaceView {
    func importManifest() {
        do {
            guard let file = ManifestFiles.selectImport() else { return }
            importPlan = try model.previewImport(from: file)
        } catch {
            model.message = ManifestFiles.message(error)
        }
    }

    func exportManifest(_ project: ProjectDefinition) {
        do {
            exportDraft = .init(data: try ProjectManifest.export(project),
                                directory: URL(fileURLWithPath: project.rootPath, isDirectory: true))
        } catch {
            model.message = ManifestFiles.message(error)
        }
    }

    func showManagedManifest(_ project: ProjectDefinition) {
        do {
            if let file = try ManifestFiles.managed.existingFile(for: project.id) {
                NSWorkspace.shared.activateFileViewerSelecting([file])
            } else {
                let destination = ManifestFiles.managed.file(for: project.id)
                exportDraft = .init(data: try ProjectManifest.export(project),
                                    directory: destination.deletingLastPathComponent(),
                                    managedProjectID: project.id)
            }
        } catch {
            model.message = ManifestFiles.message(error)
        }
    }

    func reviewManagedManifest(_ project: ProjectDefinition) {
        do {
            guard let file = try ManifestFiles.managed.existingFile(for: project.id) else {
                throw ManagedManifestDirectory.LocationError.missingManifest
            }
            importPlan = try model.previewImport(from: file)
        } catch {
            model.message = ManifestFiles.message(error)
        }
    }

    func openProjectManifest(_ project: ProjectDefinition) {
        let root = URL(fileURLWithPath: project.rootPath, isDirectory: true)
            .standardizedFileURL.resolvingSymlinksInPath()
        let file = root.appendingPathComponent("devdock.json")
        do {
            if !FileManager.default.fileExists(atPath: file.path) {
                let data = try ProjectManifest.export(project)
                try data.write(to: file, options: .atomic)
            }
            let editor = UserDefaults.standard.string(forKey: "editor") ?? "/Applications/Visual Studio Code.app"
            if FileManager.default.fileExists(atPath: editor) {
                Task {
                    _ = try? await NSWorkspace.shared.open(
                        [file], withApplicationAt: URL(fileURLWithPath: editor), configuration: .init()
                    )
                }
            } else {
                NSWorkspace.shared.open(file)
            }
        } catch {
            model.message = ManifestFiles.message(error)
        }
    }

    func reloadProjectManifest(_ project: ProjectDefinition) {
        manifestRefreshTick += 1
        let root = URL(fileURLWithPath: project.rootPath, isDirectory: true)
            .standardizedFileURL.resolvingSymlinksInPath()
        let file = root.appendingPathComponent("devdock.json")
        guard FileManager.default.fileExists(atPath: file.path) else {
            model.message = L10n.text("No devdock.json found in this project.")
            return
        }
        do {
            let plan = try model.previewImport(from: file)
            if plan.hasChanges {
                importPlan = plan
            } else {
                model.message = L10n.text("devdock.json is already in sync.")
            }
        } catch {
            model.message = ManifestFiles.message(error)
        }
    }
}

private struct ManifestDriftBanner: View {
    let review: () -> Void
    let edit: () -> Void

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: "doc.badge.gearshape")
                .foregroundStyle(.orange)
            Text(L10n.text("devdock.json in this repository differs from saved rules."))
                .font(.callout)
            Spacer(minLength: 0)
            Button(L10n.text("Edit devdock.json"), action: edit)
            Button(L10n.text("Review & Sync"), action: review)
        }
        .padding(10)
        .background(.quaternary, in: RoundedRectangle(cornerRadius: 8))
    }
}

private struct ProjectSidebarRow: View {
    let project: ProjectDefinition
    let model: WorkspaceModel
    let showSharedPortBadge: Bool

    private var activeCount: Int {
        project.services.filter {
            model.snapshot(project: project, rule: $0).state.isActive
        }.count
    }

    private var hasFailure: Bool {
        project.services.contains {
            let state = model.snapshot(project: project, rule: $0).state
            if case .failed = state { return true }
            return state == .blocked
        }
    }

    private var isFavorite: Bool {
        model.favorites.contains(project.id.uuidString)
    }

    private var sharedSummary: [(port: Int, others: [String])] {
        showSharedPortBadge ? model.sharedPortSummary(for: project) : []
    }

    var body: some View {
        HStack(spacing: 6) {
            Label(project.name, systemImage: "folder")
                .lineLimit(1)
            Spacer(minLength: 4)
            if model.manifestDriftIDs.contains(project.id) {
                Image(systemName: "doc.badge.gearshape")
                    .font(.caption2)
                    .foregroundStyle(.orange)
                    .help(L10n.text("devdock.json in this repository differs from saved rules."))
            }
            if !sharedSummary.isEmpty {
                let tooltip = sharedSummary.map { ":\($0.port) (\($0.others.joined(separator: ", ")))" }
                    .joined(separator: " · ")
                Image(systemName: "arrow.triangle.branch")
                    .font(.caption2)
                    .foregroundStyle(.orange)
                    .help("\(L10n.text("Shared port")): \(tooltip)")
            }
            if isFavorite {
                Image(systemName: "pin.fill")
                    .font(.caption2)
                    .foregroundStyle(.yellow)
                    .help(L10n.text("Pinned to top"))
            }
            if hasFailure {
                Circle()
                    .fill(.red)
                    .frame(width: 7, height: 7)
            }
            if activeCount > 0 {
                HStack(spacing: 3) {
                    Circle()
                        .fill(.green)
                        .frame(width: 6, height: 6)
                    Text(verbatim: "\(activeCount)")
                        .font(.caption2.monospacedDigit())
                        .foregroundStyle(.secondary)
                }
            }
        }
    }
}
