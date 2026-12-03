import Foundation

/// Resuming AI sessions after an update relaunch (AUTORESUME, `TerminalTabsViewModel+UpdateResume`).
extension Timing {
    /// The wait before the first tab is resumed: the restored shells start and print their first prompt meanwhile.
    static let updateResumeFirstDelay: Duration = .milliseconds(1500)
    /// The wait between two tabs' resumes (in strip order), so the agents do not all start in the same instant.
    static let updateResumeStagger: Duration = .milliseconds(800)
    /// The wait before a tab whose shell is not at its prompt yet is checked again.
    static let updateResumeRetryInterval: Duration = .milliseconds(500)
    /// How old the "relaunched after an update" marker may be and still resume anything: a relaunch that took longer
    /// (an update that was cancelled and a later normal launch) only shows the Resume offers.
    static let updateResumeMarkerMaxAge: TimeInterval = 600
}
