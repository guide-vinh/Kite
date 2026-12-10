import Foundation

/// One hub dashboard file as read (HUBV2): its text and modification date, or why not.
enum HubFileRead: Sendable, Equatable {
    case text(String, modified: Date?)
    case problem(HubFileProblem)
}
