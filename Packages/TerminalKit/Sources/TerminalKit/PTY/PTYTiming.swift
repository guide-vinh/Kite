/// Durations of the PTY session layer (CLAUDE.md §4: no inline magic numbers).
enum PTYTiming {
    /// After the shell has exited and been reaped, how long the reader may keep draining the master before it is
    /// stopped and `onExit` fires.
    ///
    /// Normally the master reports end of file as soon as the last slave descriptor closes, which is right after the
    /// shell exits, so the reader ends within milliseconds and this bound is never reached. It is reached only when
    /// something else keeps the slave open (a background job the shell left behind). 500 ms lets the last output of
    /// the shell (a few read chunks) be delivered, yet the tab shows its exit status without a visible delay.
    static let outputDrainTimeout: Duration = .milliseconds(500)
}
