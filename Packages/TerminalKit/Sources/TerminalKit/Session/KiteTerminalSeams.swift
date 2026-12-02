import AppKit

/// What `KiteTerminalSession` lets tests replace: the PTY spawn step, the reaper, how wakes reach the main actor,
/// the resize throttle's clock and whether Reduce Motion is on (the view's cursor blink; tests must not depend on the
/// machine's accessibility setting, CLAUDE.md §8).
/// The defaults are what the app uses.
struct KiteTerminalSeams: Sendable {
    var launcher: PseudoTerminal.Launcher = PseudoTerminal.defaultLauncher
    var reaper = ChildProcessReaper(gracePeriod: TerminalKitTiming.terminationGracePeriod)
    var wakeScheduler: TerminalWakeCoalescer.Scheduler = TerminalWakeCoalescer.mainActorTask
    var resizeClock = TerminalResizeClock.live
    var reduceMotion: @MainActor @Sendable () -> Bool = { NSWorkspace.shared.accessibilityDisplayShouldReduceMotion }
}
