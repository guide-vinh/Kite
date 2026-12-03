import Foundation

/// Resuming AI sessions after an update relaunch (AUTORESUME, `TerminalTabsViewModel+UpdateResume`).
extension Limits {
    /// How many times a tab's shell is checked for its prompt (`Timing.updateResumeRetryInterval` apart) before its
    /// resume is given up; the tab keeps its Resume offer then.
    static let updateResumeReadinessChecks = 20
}
