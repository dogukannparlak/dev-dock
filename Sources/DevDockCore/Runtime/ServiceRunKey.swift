import Foundation

public struct ServiceRunKey: Hashable, Sendable {
    public let projectID: UUID
    public let serviceID: UUID

    public init(projectID: UUID, serviceID: UUID) {
        self.projectID = projectID
        self.serviceID = serviceID
    }
}
