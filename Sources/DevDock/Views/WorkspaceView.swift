import AppKit
import DevDockCore
import SwiftUI

struct WorkspaceView: View {
    @Environment(\.openWindow) private var openWindow
    @Bindable var model: WorkspaceModel
    @State private var selection: UUID?
    @State private var editedRule: ServiceRule?
    @State private var discovery: DiscoveryRequest?
    @State private var importPlan: ProjectImportPlan?
    @State private var exportDraft: ManifestExportView.Draft?
    @State private var stopProject: ProjectDefinition?

    var body: some View {
        NavigationSplitView {
            List(selection: $selection) {
                ForEach(model.projects) { project in
                    Label(project.name, systemImage: "folder")
                        .tag(project.id)
                }
            }
            .navigationTitle(L10n.text("Projects"))
            .navigationSplitViewColumnWidth(min: 170, ideal: 220)
            .toolbar {
                Button(L10n.text("Ports"), systemImage: "network") { model.showPorts = true }
                Button(L10n.text("Actions"), systemImage: "magnifyingglass") { model.showPalette = true }
                    .keyboardShortcut("k")
                Button(L10n.text("Add Project"), systemImage: "folder.badge.plus", action: addProject)
                Button(L10n.text("Scan Workspace"), systemImage: "doc.text.magnifyingglass") {
                    discovery = DiscoveryRequest(folder: nil)
                }
                Button(L10n.text("Import JSON"), systemImage: "square.and.arrow.down", action: importManifest)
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
        .onChange(of: model.selectedProject) { _, project in
            if let project { selection = project }
            model.selectedProject = nil
        }
        .sheet(isPresented: $model.showPorts) { PortListView(model: model) }
        .sheet(isPresented: $model.showPalette) { CommandPalette(model: model) }
        .onAppear {
            if selection == nil { selection = model.projects.first?.id }
            model.shortcut.open = { [openWindow, weak workspace = model] in
                openWindow(id: "workspace")
                NSApp.activate(ignoringOtherApps: true)
                workspace?.showPorts = true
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
        .alert(L10n.text("DevDock"), isPresented: messagePresented) {
            Button(L10n.text("OK")) { model.message = nil }
        } message: {
            Text(model.message ?? "")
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
    }

    private var messagePresented: Binding<Bool> {
        Binding(get: { model.message != nil && model.conflict == nil }, set: { if !$0 { model.message = nil } })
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
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                ProjectActions(project: project, model: model)
                Text(project.rootPath)
                    .foregroundStyle(.secondary)
                    .textSelection(.enabled)
                ForEach(project.services) { rule in
                    ServiceCard(project: project, rule: rule, model: model) { editedRule = rule }
                }
                if project.services.isEmpty {
                    Button(L10n.text("Add Service"), systemImage: "plus") { addService() }
                }
            }
            .padding(24)
            .frame(maxWidth: 980)
            .frame(maxWidth: .infinity)
        }
        .navigationTitle(project.name)
        .toolbar {
            if model.stackProjectID == project.id {
                Button(L10n.text("Cancel Startup")) { model.cancelStack() }
            } else {
                Button(L10n.text("Start All"), systemImage: "play.circle") { model.startStack(project: project) }
                    .disabled(project.services.isEmpty || model.stackProjectID != nil || model.conflict != nil
                              || !model.canStart(projectID: project.id))
            }
            Button(L10n.text("Stop All"), systemImage: "stop.circle") { stopProject = project }
                .disabled(!project.services.contains { model.snapshot(project: project, rule: $0).state.isActive }
                          && model.stackProjectID != project.id)
            Button(L10n.text("Add Service"), systemImage: "plus", action: addService)
            Menu(L10n.text("Project Manifest"), systemImage: "doc.text") {
                Button(L10n.text("Export JSON")) { exportManifest(project) }
                Button(L10n.text("Show Managed Manifest in Finder")) { showManagedManifest(project) }
                Button(L10n.text("Review Managed Manifest Changes")) { reviewManagedManifest(project) }
            }
        }
    }

    private func importManifest() {
        do {
            guard let file = ManifestFiles.selectImport() else { return }
            importPlan = try model.previewImport(from: file)
        } catch {
            model.message = ManifestFiles.message(error)
        }
    }

    private func exportManifest(_ project: ProjectDefinition) {
        do {
            exportDraft = .init(data: try ProjectManifest.export(project),
                                directory: URL(fileURLWithPath: project.rootPath, isDirectory: true))
        } catch {
            model.message = ManifestFiles.message(error)
        }
    }

    private func showManagedManifest(_ project: ProjectDefinition) {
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

    private func reviewManagedManifest(_ project: ProjectDefinition) {
        do {
            guard let file = try ManifestFiles.managed.existingFile(for: project.id) else {
                throw ManagedManifestDirectory.LocationError.missingManifest
            }
            importPlan = try model.previewImport(from: file)
        } catch {
            model.message = ManifestFiles.message(error)
        }
    }

    private func addService() {
        editedRule = ServiceRule(name: "", command: "")
    }
}
