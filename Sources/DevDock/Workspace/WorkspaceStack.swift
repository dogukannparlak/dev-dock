import DevDockCore
import Foundation

extension WorkspaceModel {
    func startStack(project: ProjectDefinition, skipSetupCheck: Bool = false) {
        guard let first = project.services.first else { return }
        if !skipSetupCheck && !project.setup.isEmpty {
            Task { [weak self] in
                let checks = await SetupRunner.checkAll(project: project)
                let missing = checks.filter { !$0.satisfied }.map(\.step)
                guard let self else { return }
                if !missing.isEmpty {
                    pendingSetup = PendingSetup(project: project, missing: missing) { [weak self] in
                        self?.startStack(project: project, skipSetupCheck: true)
                    }
                } else {
                    startStack(LaunchRequest(project: project, rule: first, following: Array(project.services.dropFirst())))
                }
            }
            return
        }
        startStack(LaunchRequest(project: project, rule: first, following: Array(project.services.dropFirst())))
    }

    func startStack(_ request: LaunchRequest) {
        guard stackTask == nil, canStart(projectID: request.project.id) else { return }
        let generation = UUID()
        stackGeneration = generation
        stackProjectID = request.project.id
        stackTask = Task { [weak self] in
            await self?.runStack(request)
            if self?.stackGeneration == generation {
                self?.stackProjectID = nil
                self?.stackTask = nil
            }
        }
    }

    private func runStack(_ request: LaunchRequest) async {
        for index in request.rules.indices {
            guard !Task.isCancelled, canStart(projectID: request.project.id) else { return }
            let rule = request.rules[index]
            let step = LaunchRequest(
                project: request.project, rule: rule,
                following: Array(request.rules.dropFirst(index + 1)), port: index == 0 ? request.port : nil
            )
            do {
                _ = try await begin(step)
                try await waitUntilReady(step)
            } catch {
                await refreshSnapshots()
                if !Task.isCancelled { show(error, request: step) }
                return
            }
        }
    }

    private func waitUntilReady(_ request: LaunchRequest) async throws {
        let key = key(project: request.project, rule: request.rule)
        while true {
            try Task.checkCancellation()
            let current = await supervisor.refresh()[key] ?? ServiceSnapshot()
            if current.state == .completed { return }
            if request.rule.kind == .service, case .running(_, let observedPort) = current.state,
               current.requestedPort == observedPort { return }
            if !current.state.isActive {
                throw current.error ?? WorkspaceFailure.serviceExited(request.rule.name, current.state)
            }
            try await Task.sleep(for: .milliseconds(150))
        }
    }

    func cancelStack() {
        stackTask?.cancel()
        stackGeneration = UUID()
        stackTask = nil
        stackProjectID = nil
    }
}
