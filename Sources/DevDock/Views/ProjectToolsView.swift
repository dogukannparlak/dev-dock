import AppKit
import DevDockCore
import SwiftUI

struct SetupPromptSheet: View {
    let pending: WorkspaceModel.PendingSetup
    let model: WorkspaceModel
    @State private var isInstalling = false
    @State private var log = ""
    @State private var failure: String?
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(L10n.text("Missing prerequisites")).font(.title2)
            Text(L10n.text("These setup checks failed before launch. Already installed items were skipped."))
                .foregroundStyle(.secondary)
            VStack(alignment: .leading, spacing: 8) {
                ForEach(pending.missing) { step in
                    VStack(alignment: .leading, spacing: 2) {
                        Label(step.name, systemImage: "exclamationmark.triangle.fill")
                            .foregroundStyle(.orange)
                            .font(.headline)
                        if let command = step.install {
                            Text(command)
                                .font(.caption.monospaced())
                                .foregroundStyle(.secondary)
                                .lineLimit(2)
                        } else if let app = step.openApp {
                            Text(app)
                                .font(.caption.monospaced())
                                .foregroundStyle(.secondary)
                        }
                    }
                }
            }
            if !log.isEmpty {
                ScrollView {
                    Text(log)
                        .font(.caption.monospaced())
                        .textSelection(.enabled)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                .frame(height: 140)
                .padding(8)
                .background(.quaternary, in: RoundedRectangle(cornerRadius: 6))
            }
            if let failure {
                Text(failure).foregroundStyle(.red).font(.callout)
            }
            HStack {
                Button(L10n.text("Cancel")) {
                    model.pendingSetup = nil
                    dismiss()
                }
                .keyboardShortcut(.cancelAction)
                .disabled(isInstalling)
                Spacer()
                Button(L10n.text("Start Anyway")) {
                    let proceed = pending.proceed
                    model.pendingSetup = nil
                    dismiss()
                    Task { await proceed() }
                }
                .disabled(isInstalling)
                Button(L10n.text(isInstalling ? "Installing..." : "Install & Start")) {
                    Task { await installAndStart() }
                }
                .keyboardShortcut(.defaultAction)
                .disabled(isInstalling)
            }
        }
        .padding(22)
        .frame(width: 540)
    }

    private func installAndStart() async {
        isInstalling = true
        failure = nil
        log = ""
        for step in pending.missing {
            log += "▸ \(step.name)\n"
            if let appPath = step.openApp, !appPath.isEmpty {
                let url = URL(fileURLWithPath: appPath)
                if FileManager.default.fileExists(atPath: url.path) {
                    NSWorkspace.shared.open(url)
                    log += "Opened \(url.lastPathComponent)\n"
                } else {
                    failure = "\(step.name): \(appPath) not found."
                    isInstalling = false
                    return
                }
            }
            if step.install != nil {
                let result = await SetupRunner.install(step: step, project: pending.project)
                if !result.output.isEmpty { log += result.output + "\n" }
                if !result.succeeded {
                    failure = "\(step.name) failed (exit \(result.exitCode))."
                    isInstalling = false
                    return
                }
            }
        }
        isInstalling = false
        let proceed = pending.proceed
        model.pendingSetup = nil
        dismiss()
        await proceed()
    }
}

struct ProjectBuildsSection: View {
    let project: ProjectDefinition

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(L10n.text("Builds")).font(.headline)
            ForEach(project.builds) { rule in
                BuildRuleCard(project: project, rule: rule)
            }
        }
    }
}

private struct BuildRuleCard: View {
    let project: ProjectDefinition
    let rule: BuildRule
    @State private var status: BuildStatus?
    @State private var isBuilding = false
    @State private var output = ""
    @State private var confirmPrune = false

    private var currentStatus: BuildStatus {
        status ?? BuildManager.status(for: rule, project: project)
    }

    var body: some View {
        let info = currentStatus
        GroupBox {
            VStack(alignment: .leading, spacing: 10) {
                Text(rule.command)
                    .font(.caption.monospaced())
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .truncationMode(.middle)
                    .textSelection(.enabled)
                versionSummary(info)
                HStack(spacing: 8) {
                    Button(L10n.text(isBuilding ? "Building..." : "Build Now"), systemImage: "hammer") {
                        Task { await runBuild() }
                    }
                    .disabled(isBuilding)
                    if let appPath = rule.installedAppPath, FileManager.default.fileExists(atPath: appPath) {
                        Button(L10n.text("Open App"), systemImage: "macwindow") {
                            NSWorkspace.shared.open(URL(fileURLWithPath: appPath))
                        }
                    }
                    Button(L10n.text("Builds Folder"), systemImage: "folder") {
                        let root = URL(fileURLWithPath: project.rootPath, isDirectory: true)
                        let dir = root.appendingPathComponent(rule.outputDir, isDirectory: true)
                        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
                        NSWorkspace.shared.open(dir)
                    }
                    Spacer()
                    if !info.staleArtifacts.isEmpty {
                        let sizeText = info.reclaimableBytes.formatted(.byteCount(style: .file))
                        Button(
                            "\(L10n.text("Clean Old Builds")) (\(info.staleArtifacts.count) · \(sizeText))",
                            systemImage: "trash",
                            role: .destructive
                        ) {
                            confirmPrune = true
                        }
                        .disabled(isBuilding)
                    }
                }
                if !info.artifacts.isEmpty {
                    VStack(alignment: .leading, spacing: 6) {
                        ForEach(info.artifacts.prefix(5)) { artifact in
                            HStack(spacing: 8) {
                                Text(artifact.name).font(.caption.monospaced()).lineLimit(1)
                                Spacer()
                                Text(artifact.bytes.formatted(.byteCount(style: .file)))
                                    .font(.caption.monospacedDigit())
                                    .foregroundStyle(.secondary)
                                Button(L10n.text("Open")) {
                                    NSWorkspace.shared.open(artifact.url)
                                }
                                .controlSize(.small)
                                if artifact.url.pathExtension == "app", let targetPath = rule.installedAppPath {
                                    Button(L10n.text("Install")) {
                                        installArtifact(artifact.url, to: targetPath, openAfter: false)
                                    }
                                    .controlSize(.small)
                                    Button(L10n.text("Install & Open")) {
                                        installArtifact(artifact.url, to: targetPath, openAfter: true)
                                    }
                                    .controlSize(.small)
                                }
                            }
                        }
                    }
                }
                if !output.isEmpty {
                    ScrollView {
                        Text(output)
                            .font(.caption.monospaced())
                            .textSelection(.enabled)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .frame(height: 110)
                    .padding(6)
                    .background(.quaternary, in: RoundedRectangle(cornerRadius: 6))
                }
            }
            .padding(8)
        } label: {
            HStack {
                Text(rule.name).font(.headline)
                Spacer()
                if rule.installedAppPath != nil {
                    Text(L10n.text(info.needsRebuild ? "Rebuild recommended" : "Up to date"))
                        .font(.caption)
                        .foregroundStyle(info.needsRebuild ? .orange : .green)
                }
            }
        }
        .onAppear { status = BuildManager.status(for: rule, project: project) }
        .confirmationDialog(
            L10n.text("Delete old build artifacts?"),
            isPresented: $confirmPrune,
            titleVisibility: .visible
        ) {
            Button(L10n.text("Clean Old Builds"), role: .destructive) {
                _ = try? BuildManager.pruneOldArtifacts(rule: rule, project: project)
                status = BuildManager.status(for: rule, project: project)
            }
            Button(L10n.text("Cancel"), role: .cancel) {}
        } message: {
            let names = info.staleArtifacts.map(\.name).joined(separator: ", ")
            let sizeText = info.reclaimableBytes.formatted(.byteCount(style: .file))
            Text(verbatim: "\(names) (\(sizeText))")
        }
    }

    @ViewBuilder
    private func versionSummary(_ info: BuildStatus) -> some View {
        let repoLabel = [
            info.repoVersion.map { "v\($0)" },
            info.gitSHA.map { info.gitDirty ? "\($0)*" : $0 }
        ].compactMap { $0 }.joined(separator: " · ")
        HStack(spacing: 12) {
            if !repoLabel.isEmpty {
                Text(verbatim: "\(L10n.text("Repo")): \(repoLabel)")
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(.secondary)
            }
            if rule.installedAppPath != nil {
                let installed = info.installedVersion.map { "v\($0)" }
                    ?? L10n.text(info.installedExists ? "Unknown" : "Not installed")
                Text(verbatim: "\(L10n.text("Installed")): \(installed)")
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(.secondary)
            }
            Text(verbatim: "\(L10n.text("Next artifact")): \(BuildManager.resolvedArtifactName(rule: rule, project: project))")
                .font(.caption.monospaced())
                .foregroundStyle(.secondary)
                .lineLimit(1)
                .truncationMode(.middle)
        }
    }

    private func installArtifact(_ source: URL, to targetPath: String, openAfter: Bool) {
        let destination = URL(fileURLWithPath: targetPath)
        do {
            if FileManager.default.fileExists(atPath: destination.path) {
                try FileManager.default.removeItem(at: destination)
            }
            try FileManager.default.copyItem(at: source, to: destination)
            output = "\(L10n.text("Installed")): \(destination.path)"
            status = BuildManager.status(for: rule, project: project)
            if openAfter {
                NSWorkspace.shared.open(destination)
            }
        } catch {
            output = error.localizedDescription
        }
    }

    private func runBuild() async {
        isBuilding = true
        output = ""
        let result = await BuildManager.runBuild(rule: rule, project: project)
        output = result.output.isEmpty
            ? (result.succeeded ? L10n.text("Completed") : "Exit \(result.exitCode)")
            : result.output
        status = BuildManager.status(for: rule, project: project)
        isBuilding = false
    }
}
