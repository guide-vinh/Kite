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

    /// Whether the sheet offers "Run Without Repository Hooks".
    var offersRunWithoutHooks: Bool {
        report.hasOnlyHooks
    }
}
