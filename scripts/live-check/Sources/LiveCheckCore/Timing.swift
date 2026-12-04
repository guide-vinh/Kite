import Foundation

/// Every duration of the harness. No other file waits with a literal.
public enum Timing {
    /// Upper bound for one external tool (git, codesign, defaults, ps, screencapture, lsregister).
    public static let toolTimeout: Duration = .seconds(60)
    /// One run of the copy's fixture shell asking what `claude` / `codex` resolve to (`CopyShellProbe`).
    public static let shellProbeTimeout: Duration = .seconds(20)
    /// After `terminate()`, how long to wait for the copy to exit before `forceTerminate()`.
    public static let terminateWait: Duration = .seconds(5)
    /// After `forceTerminate()`, how long to wait before reporting that the copy is still running.
    public static let forceTerminateWait: Duration = .seconds(3)
    /// From the launch request until the copy reports itself as finished launching.
    public static let launchTimeout: Duration = .seconds(20)
    /// Until the copy shows a normal window after launching.
    public static let windowTimeout: Duration = .seconds(10)
    /// Default bound of `Waiter` when a check gives none.
    public static let defaultWait: Duration = .seconds(5)
    /// Poll interval of `Waiter` and of the terminate waits.
    public static let pollInterval: Duration = .milliseconds(100)
    /// Pause between two posted key events so the copy's event queue keeps their order.
    public static let keyEventGap: Duration = .milliseconds(15)
    /// Default upper bound of one check run (`CheckDefinition.timeout`).
    public static let checkTimeout: Duration = .seconds(300)
    /// Length of the V1.soak output soak.
    public static let soakDuration: Duration = .seconds(30 * 60)
    /// Interval of memory/CPU samples and screenshots during a long check.
    public static let soakSampleInterval: Duration = .seconds(5 * 60)
    /// Upper bound of the V1.soak run: the soak plus setup and the final checks.
    public static let soakTimeout: Duration = .seconds(35 * 60)
    /// Pause after an input event before a screenshot, so the copy has drawn the result.
    public static let settleAfterInput: Duration = .milliseconds(300)
    /// After one `activate()` of the copy before a check, how long to wait for it to become frontmost.
    public static let reactivateWait: Duration = .seconds(3)
    /// `explore`: after the hidden, non-activating launch, how long to wait before checking that focus did not move.
    public static let exploreFocusSettle: Duration = .seconds(1)
    /// `explore` with a seeded `projects.windows`: how long to wait for the restored project windows (the Welcome
    /// window opens them after its launch restore) before the dump.
    public static let exploreRestoreWait: Duration = .seconds(15)
    /// `explore`: after the restored windows appeared, a pause so their Accessibility trees are filled.
    public static let exploreTreeSettle: Duration = .seconds(3)
    /// `guard-selftest`: a main-run-loop timer fires after this delay…
    public static let runLoopProbeDelay: Duration = .milliseconds(50)
    /// …and must have fired within this bound (else NSWorkspace readings could be stale).
    public static let runLoopProbeWait: Duration = .seconds(2)
}
