import TerminalCore

/// The settings of a Kite terminal session that the App chooses (read for each new session).
public struct KiteTerminalOptions: Sendable, Equatable {
    /// Which Option key acts as Meta; left by default (DECISIONS 2026-11-04 Q3).
    public var optionAsMeta: KiteOptionAsMeta
    /// Lines of scrollback kept, within `scrollbackLineRange` (DECISIONS 2026-11-04 Q1).
    public var scrollbackLines: Int

    /// Left Option as Meta, `TerminalDefaults.scrollbackLines` of scrollback.
    public static let `default` = KiteTerminalOptions()

    /// The scrollback lengths the setting accepts (DECISIONS 2026-11-04 Q1).
    public static let scrollbackLineRange: ClosedRange<Int> =
        TerminalDefaults.minScrollbackLines ... TerminalDefaults.maxScrollbackLines

    /// `scrollbackLines` is clamped to `scrollbackLineRange`.
    public init(optionAsMeta: KiteOptionAsMeta = .left, scrollbackLines: Int = TerminalDefaults.scrollbackLines) {
        self.optionAsMeta = optionAsMeta
        self.scrollbackLines = min(
            max(scrollbackLines, Self.scrollbackLineRange.lowerBound),
            Self.scrollbackLineRange.upperBound
        )
    }
}
