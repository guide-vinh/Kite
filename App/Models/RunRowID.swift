import Foundation

/// The selection of the Run segment's one list (step 47): a task row (its `ProjectTask.id`) or a problem row.
enum RunRowID: Sendable, Hashable {
    case task(String)
    case problem(Int)
}
