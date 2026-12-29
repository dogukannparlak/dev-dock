import DevDockCore
import Foundation

struct LaunchRequest {
    let project: ProjectDefinition
    let rules: [ServiceRule]
    var port: Int?

    var rule: ServiceRule { rules[0] }

    init(project: ProjectDefinition, rule: ServiceRule, following: [ServiceRule] = [], port: Int? = nil) {
        self.project = project
        self.rules = [rule] + following
        self.port = port
    }

    struct Conflict: Identifiable {
        let id = UUID()
        var request: LaunchRequest
        let occupied: PortConflict
        var force = false
    }
}
