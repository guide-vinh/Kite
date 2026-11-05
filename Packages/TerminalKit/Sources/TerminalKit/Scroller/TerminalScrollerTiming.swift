/// Durations of the terminal overlay scroller (brief TS; CLAUDE.md §4: no inline numbers), close to the system
/// overlay scrollers.
enum TerminalScrollerTiming {
    /// How long the scroller stays after the last scroll (or after the pointer leaves the edge) before it fades.
    static let fadeDelay: Duration = .milliseconds(800)
    /// How long the fade-in takes.
    static let fadeInDuration: Duration = .milliseconds(100)
    /// How long the fade-out takes.
    static let fadeOutDuration: Duration = .milliseconds(300)
}
