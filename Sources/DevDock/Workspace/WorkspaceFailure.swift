import DevDockCore

enum WorkspaceFailure: Error {
    case serviceExited(String, ServiceRuntimeState)
}
