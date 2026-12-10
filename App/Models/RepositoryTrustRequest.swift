import CoreKit
import Foundation

/// One open question of the trust step: the action, what the repository would run, and the project window it shows
/// in.
struct RepositoryTrustRequest: Identifiable, Sendable, Equatable {
    let id: UUID
    let action: RepositoryTrustAction
    let report: RepositoryCodeReport
    /// The project whose window shows the sheet (the window the action was started from).
    let origin: URL

    init(action: RepositoryTrustAction, report: RepositoryCodeReport, origin: URL, id: UUID = UUID()) {
        self.id = id
        self.action = action
        self.report = report
        self.origin = origin
    }

    /// What the sheet lists: the part of `report` this action's git command can run. Trust still covers the whole
    /// report (its fingerprint).
    var shownItems: [RepositoryCodeItem] {
        action.code(in: report)
    }

    /// Whether the sheet offers "Run Without Repository Hooks": everything this action would run is a hook.
    var offersRunWithoutHooks: Bool {
        let shown = shownItems
        return !shown.isEmpty && shown.allSatisfy(\.kind.isHook)
    }
}
