import CoreKit
import Foundation

/// One group of the Run segment's task list with its tasks in detection order (step 47). Empty groups are left out.
struct RunTaskSection: Sendable, Equatable, Identifiable {
    let group: RunTaskGroup
    let tasks: [ProjectTask]

    var id: RunTaskGroup {
        group
    }

    /// `tasks` grouped Make / Scripts / Swift; each group keeps the detector's order.
    static func sections(of tasks: [ProjectTask]) -> [RunTaskSection] {
        RunTaskGroup.allCases.compactMap { group in
            let members = tasks.filter { RunTaskGroup(kind: $0.kind) == group }
            return members.isEmpty ? nil : RunTaskSection(group: group, tasks: members)
        }
    }
}
