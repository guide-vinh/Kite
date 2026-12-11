import Foundation

/// Durations of the run's safety waits (brief LC2-p5).
public extension Timing {
    /// Screen locked: poll the session this often…
    static let lockPollInterval: Duration = .seconds(30)
    /// …for at most this long; then the remaining checks are NOT RUN.
    static let lockPauseLimit: Duration = .seconds(2 * 60 * 60)
    /// Another app frontmost: poll this often…
    static let focusWaitPoll: Duration = .seconds(5)
    /// …for at most this long; then the check is NOT RUN.
    static let focusWaitLimit: Duration = .seconds(10 * 60)
    /// HARNESSSTUCK, hosted runner only (`FocusRecoveryPolicy`): nobody brings the copy back there, so a wait for it
    /// ends after this, well inside idle-window.sh's part limits and its hosted front-app grace.
    static let hostedFocusWaitLimit: Duration = .seconds(15)
    /// Focus-safe mode: after the first pass, how long the queued checks wait for the copy to come to the front
    /// (polled every `focusWaitPoll`; a lock pause does not count) before they are reported QUEUED.
    static let focusQueueLimit: Duration = .seconds(20 * 60)
    /// After a FAIL: the Accessibility messaging timeout of the "does the copy answer" read (`CopyHangProbe`)...
    static let hangProbeTimeoutSeconds = 2
    /// ...and the length of the `sample` of an unresponsive copy.
    static let hangSampleSeconds = 3
    /// During a check: how often the background watch reads the session lock state.
    static let lockWatchInterval: Duration = .seconds(1)
    /// During a check: how often the background watch samples the copy's sockets (`ps` + `lsof`).
    static let networkWatchInterval: Duration = .seconds(10)
}
