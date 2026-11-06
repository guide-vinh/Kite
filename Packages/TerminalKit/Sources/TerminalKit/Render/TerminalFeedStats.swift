/// Counts of the engine's feed lock holds (brief T18 fix round 1): how many there were, and the most bytes and the
/// most work (cells written, blanked or shifted) one of them parsed. Tests read it to check the parse slice and the
/// work bound without timing anything.
struct TerminalFeedStats: Sendable, Equatable {
    private(set) var holds = 0
    private(set) var maxBytes = 0
    private(set) var maxWork = 0

    mutating func note(bytes: Int, work: Int) {
        holds += 1
        maxBytes = max(maxBytes, bytes)
        maxWork = max(maxWork, work)
    }
}
