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
    /// During a check: how often the background watch reads the session lock state.
    static let lockWatchInterval: Duration = .seconds(1)
    /// During a check: how often the background watch samples the copy's sockets (`ps` + `lsof`).
    static let networkWatchInterval: Duration = .seconds(10)
}
