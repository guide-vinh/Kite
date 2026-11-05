/// A program-specific fact a committed recording must show, checked on its sequence inventory and events.
enum SessionFixtureFact: String, Sendable, CaseIterable {
    /// Enters and leaves the alternate screen (1049, or 47/1047).
    case alternateScreenRoundTrip
    /// Sets at least one colour with SGR.
    case sgrColour
    /// The script resized the terminal (an `r` event).
    case resizeEvent

    /// Alternate-screen modes; a recording must set and reset the same one.
    private static let alternateScreenModes = ["1049", "1047", "47"]

    /// The facts asserted per recording name. A recording without an entry fails the replay tests, so every new
    /// recording gets its facts declared.
    static let expected: [String: Set<SessionFixtureFact>] = [
        "vim": [.alternateScreenRoundTrip, .resizeEvent],
        "less": [.alternateScreenRoundTrip, .resizeEvent],
        "git-log-p": [.sgrColour],
        "git-diff": [.sgrColour],
    ]

    /// Whether `recording`, with the inventory `lines`, shows this fact.
    func holds(in recording: TermRecording, inventory lines: [String]) -> Bool {
        switch self {
        case .alternateScreenRoundTrip:
            Self.alternateScreenModes.contains { mode in
                lines.contains("csi ? h \(mode)") && lines.contains("csi ? l \(mode)")
            }
        case .sgrColour:
            lines.contains { line in
                line.hasPrefix(Self.sgrPrefix) && SGRSelectors.isColour(String(line.dropFirst(Self.sgrPrefix.count)))
            }
        case .resizeEvent:
            !recording.resizes.isEmpty
        }
    }

    private static let sgrPrefix = "csi m "
}
