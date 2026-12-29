import AppKit
import DevDockCore
import SwiftUI
import UniformTypeIdentifiers

struct SettingsView: View {
    let model: WorkspaceModel

    var body: some View {
        TabView {
            GeneralSettingsTab(model: model)
                .tabItem { Label(L10n.text("General"), systemImage: "gearshape") }
            ScanRootsSettingsTab(session: model.discovery)
                .tabItem { Label(L10n.text("Scan roots"), systemImage: "folder.badge.gearshape") }
            UpdatesSettingsTab(model: model, updater: model.updater)
                .tabItem { Label(L10n.text("Updates"), systemImage: "arrow.triangle.2.circlepath") }
        }
        .padding(18)
        .frame(width: 520, height: 380)
    }
}

private struct GeneralSettingsTab: View {
    let model: WorkspaceModel
    @AppStorage(L10n.preferenceKey) private var appLanguage = AppLanguage.system.rawValue
    @AppStorage("editor") private var editor = "/Applications/Visual Studio Code.app"
    @AppStorage("autoSelectNextFreePort") private var autoSelectNextFreePort = false
    @AppStorage("showSharedPortBadge") private var showSharedPortBadge = true

    private var editorName: String {
        URL(fileURLWithPath: editor).deletingPathExtension().lastPathComponent
    }

    var body: some View {
        Form {
            Section(L10n.text("Language")) {
                Picker(L10n.text("App language"), selection: $appLanguage) {
                    ForEach(AppLanguage.allCases) { option in
                        Text(option.displayName).tag(option.rawValue)
                    }
                }
            }
            Section(L10n.text("Editor")) {
                LabeledContent(L10n.text("Default editor")) {
                    HStack {
                        Text(editorName).lineLimit(1)
                        Button(L10n.text("Choose Editor"), action: chooseEditor)
                    }
                }
                Text(editor)
                    .font(.caption.monospaced())
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .truncationMode(.middle)
            }
            Section(L10n.text("Ports")) {
                Picker(L10n.text("Global port shortcut"), selection: Binding(
                    get: { model.shortcut.selection },
                    set: { model.shortcut.register($0) }
                )) {
                    ForEach(PortShortcut.choices.indices, id: \.self) { index in
                        Text(PortShortcut.choices[index]).tag(index)
                    }
                }
                if model.shortcut.unavailable {
                    Text(L10n.text("Shortcut unavailable")).foregroundStyle(.red)
                }
                Toggle(
                    L10n.text("Automatically pick next free port when occupied (+1)"),
                    isOn: $autoSelectNextFreePort
                )
                Toggle(
                    L10n.text("Show shared port indicator in sidebar"),
                    isOn: $showSharedPortBadge
                )
            }
        }
        .formStyle(.grouped)
    }

    private func chooseEditor() {
        let panel = NSOpenPanel()
        panel.directoryURL = URL(fileURLWithPath: "/Applications")
        panel.allowedContentTypes = [.applicationBundle]
        if panel.runModal() == .OK, let app = panel.url {
            editor = app.path
        }
    }
}

private struct ScanRootsSettingsTab: View {
    let session: DiscoverySession

    private var defaultRootPath: String {
        URL.homeDirectory
            .appending(path: "Documents/Projects", directoryHint: .isDirectory)
            .standardizedFileURL.resolvingSymlinksInPath().path
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text(L10n.text("Scan roots")).font(.headline)
                Spacer()
                Button(L10n.text("Add root"), systemImage: "folder.badge.plus") {
                    if let folder = DiscoveryRequest.chooseFolder() {
                        session.addRoot(folder)
                    }
                }
            }
            List {
                ForEach(session.roots, id: \.path) { root in
                    let isProtected = root.standardizedFileURL.resolvingSymlinksInPath().path == defaultRootPath
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            HStack(spacing: 6) {
                                Text(root.lastPathComponent).font(.body.weight(.medium))
                                if isProtected {
                                    Text(L10n.text("Default"))
                                        .font(.caption2)
                                        .foregroundStyle(.secondary)
                                        .padding(.horizontal, 5)
                                        .padding(.vertical, 1)
                                        .background(.quaternary, in: Capsule())
                                }
                            }
                            Text(root.path)
                                .font(.caption.monospaced())
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                                .truncationMode(.middle)
                        }
                        Spacer()
                        Button(L10n.text("Remove root"), systemImage: "trash", role: .destructive) {
                            session.removeRoot(root)
                        }
                        .labelStyle(.iconOnly)
                        .disabled(isProtected)
                        .help(L10n.text("Remove root"))
                    }
                }
            }
            .listStyle(.bordered)
        }
    }
}

private struct UpdatesSettingsTab: View {
    let model: WorkspaceModel
    let updater: UpdateController
    @AppStorage("autoCheckUpdates") private var autoCheckUpdates = true
    @State private var confirmInstall = false

    var body: some View {
        Form {
            Toggle(L10n.text("Automatically check for updates on launch"), isOn: $autoCheckUpdates)
            LabeledContent(L10n.text("Current version")) {
                Text(updater.currentVersionText).monospacedDigit()
            }
            statusRow
            HStack {
                Button(L10n.text("Check for Updates")) {
                    Task { await updater.checkForUpdates() }
                }
                .disabled(isBusy)
                if case .available(_, let asset, let page) = updater.status {
                    if asset != nil, updater.canInstallInPlace {
                        Button(L10n.text("Download and Install")) {
                            confirmInstall = true
                        }
                        .disabled(isBusy)
                    } else {
                        Link(L10n.text("Open Releases Page"), destination: page)
                    }
                } else if let url = updater.releasesURL {
                    Link(L10n.text("Open Releases Page"), destination: url)
                }
            }
        }
        .formStyle(.grouped)
        .confirmationDialog(
            L10n.text("Install update and restart DevDock?"),
            isPresented: $confirmInstall,
            titleVisibility: .visible
        ) {
            Button(L10n.text("Download and Install")) {
                Task { await updater.installAvailable(using: model) }
            }
            Button(L10n.text("Cancel"), role: .cancel) {}
        } message: {
            Text(L10n.text("DevDock will stop its running services before quitting."))
        }
    }

    private var isBusy: Bool {
        switch updater.status {
        case .checking, .installing: return true
        default: return false
        }
    }

    @ViewBuilder
    private var statusRow: some View {
        switch updater.status {
        case .idle:
            Text(L10n.text("Check GitHub Releases for a newer version."))
                .foregroundStyle(.secondary)
        case .checking:
            HStack(spacing: 8) {
                ProgressView().controlSize(.small)
                Text(L10n.text("Checking for updates..."))
            }
        case .upToDate(let version):
            Text(verbatim: "\(L10n.text("You are up to date")) (v\(version))")
                .foregroundStyle(.secondary)
        case .available(let version, let asset, _):
            VStack(alignment: .leading, spacing: 4) {
                Text(verbatim: "\(L10n.text("Update available")): v\(version)")
                    .font(.headline)
                if asset == nil || !updater.canInstallInPlace {
                    Text(L10n.text("Automatic install requires a signed /Applications bundle."))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
        case .installing(let version):
            HStack(spacing: 8) {
                ProgressView().controlSize(.small)
                Text(verbatim: "\(L10n.text("Installing update")) v\(version)...")
            }
        case .failed(let message):
            Text(message).foregroundStyle(.red)
        }
    }
}
