import Foundation

/// Durations of the LC2 AI-session, secure-input and hub checks (L2.ai.*, L2.sec.*); no L2 file waits with a literal.
public extension Timing {
    /// The longest a stub runs before it ends itself (seconds, an argument of the script).
    static let stubLifetimeSeconds = 600
    /// The stub's banner shows, or its process appears under the copy, after the start line.
    static let stubStartWait: Duration = .seconds(10)
    /// A cue is acted on (the stub reads its cue file once a second) and the copy shows the result.
    static let stubCueWait: Duration = .seconds(5)
    /// A stub ends after the quit cue, Escape or ⌃C ⌃C.
    static let stubExitWait: Duration = .seconds(6)
    /// Self-test: the stub runs this long before its executable path is read.
    static let stubSelfTestSettle: Duration = .milliseconds(500)
    /// The rail poller sees an agent (or its end) and the menu bar follows (status item label, rows).
    static let menuBarSessionsWait: Duration = .seconds(20)
    /// `Timing.menuBarOutputRecency` (10 s) in the app, plus a margin: output older than that no longer reads Working.
    static let menuBarOutputQuiet: Duration = .seconds(12)
    /// The panel opens or closes after AXPress on the item, Return, or Escape.
    static let menuBarPanelWait: Duration = .seconds(5)
    /// Between keys posted to the panel (each moves the focus once).
    static let menuBarKeyGap: Duration = .milliseconds(300)
    /// L2.sec.prompt: `read -s` ends by itself after this many seconds if the posted Return never arrives.
    static let secretPromptTimeoutSeconds = 20
    /// The lock and Secure Event Input follow the prompt (the app polls every 500 ms; a margin for the pill).
    static let secureInputWait: Duration = .seconds(5)
    /// After the prompt's own timeout, until its marker shows.
    static let secretPromptEndWait: Duration = .seconds(25)
}
