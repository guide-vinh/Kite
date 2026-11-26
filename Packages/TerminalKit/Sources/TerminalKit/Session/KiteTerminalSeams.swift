/// What `KiteTerminalSession` lets tests replace: the PTY spawn step, the reaper, how wakes reach the main actor and
/// the resize throttle's clock.
/// The defaults are what the app uses.
struct KiteTerminalSeams: Sendable {
    var launcher: PseudoTerminal.Launcher = PseudoTerminal.defaultLauncher
    var reaper = ChildProcessReaper(gracePeriod: TerminalKitTiming.terminationGracePeriod)
    var wakeScheduler: TerminalWakeCoalescer.Scheduler = TerminalWakeCoalescer.mainActorTask
    var resizeClock = TerminalResizeClock.live
}
