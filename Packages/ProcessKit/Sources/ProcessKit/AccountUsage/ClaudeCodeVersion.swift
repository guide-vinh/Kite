/// A Claude Code version, from the first word of `claude --version` ("2.1.332 (Claude Code)").
struct ClaudeCodeVersion: Sendable, Equatable, Comparable {
    /// The first version Kite gives a status line: it reports the rate limits, and it finds `settings.local.json` the
    /// way `StatusLineSettingsFiles` does.
    static let minimum = ClaudeCodeVersion(parts: [2, 1, 211])

    private static let partCount = 3
    private static let partSeparator: Character = "."

    private let parts: [Int]

    private init(parts: [Int]) {
        self.parts = parts
    }

    init?(output: String) {
        guard let word = output.split(whereSeparator: \.isWhitespace).first else {
            return nil
        }
        let parts = word.split(separator: Self.partSeparator, omittingEmptySubsequences: false).map { Int($0) }
        guard parts.count == Self.partCount, !parts.contains(nil) else {
            return nil
        }
        self.parts = parts.compactMap(\.self)
    }

    static func < (lhs: ClaudeCodeVersion, rhs: ClaudeCodeVersion) -> Bool {
        lhs.parts.lexicographicallyPrecedes(rhs.parts)
    }
}
