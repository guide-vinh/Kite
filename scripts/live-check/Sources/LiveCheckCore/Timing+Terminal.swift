import Foundation

/// Durations of the terminal, window and project checks (A–R, 42.7, 42.8); no Terminal file waits with a literal.
public extension Timing {
    /// A window, sheet, panel or menu of the copy appears after the action that opens it.
    static let terminalUIWait: Duration = .seconds(5)
    /// The stand-in AI tool prints, sleeps 5 s (`FixtureContents.standInScript`) and the shell prompt comes back.
    static let standInRunWait: Duration = .seconds(15)
    /// The AI tool lookup ("Checking for …") ends with the not-found notice.
    static let aiLookupWait: Duration = .seconds(15)
    /// The shell argument of `sleep N; printf '\a'` for the bell checks, and how long to wait for the mark.
    static let terminalBellDelayArgument = "2"
    static let terminalLongBellDelayArgument = "5"
    static let terminalBellWait: Duration = .seconds(10)
    /// A running process kept alive through a check (`sleep N`), ended by ⌃C or Terminate.
    static let terminalSleepArgument = "1000"
    /// Entering or leaving full screen (its animation) until the window reports it.
    static let fullScreenWait: Duration = .seconds(8)
    /// After full screen settled, before layout frames are read.
    static let fullScreenSettle: Duration = .seconds(1)
    /// After a resize or scroll, before frames are read (the strip comes to rest on pill edges).
    static let stripSettle: Duration = .seconds(1)
    /// After a preference change, until the copy's domain shows it.
    static let prefsWait: Duration = .seconds(5)
    /// Typing check: until `cat` has written every line.
    static let typedFileWait: Duration = .seconds(10)
    /// Pause between two posted mouse events of a drag, so the copy's event queue sees each position.
    static let dragEventGap: Duration = .milliseconds(15)
    /// ROWL: until the open panel's file browser takes keys, before the first ⇧⌘G (`OpenPanelGoToPolicy`).
    static let openPanelReadyWait: Duration = .seconds(5)
    /// ROWL: after one ⇧⌘G, until the Go to field shows, before ⇧⌘G is sent again.
    static let goToFieldWait: Duration = .seconds(3)
}
