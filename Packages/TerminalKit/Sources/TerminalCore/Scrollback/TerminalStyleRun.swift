import Foundation

/// A style that applies from `start` (0-based column) up to the next run's start, or to the end of the line, in a
/// scrollback line. Holds the style value, not a table id, so scrollback never pins the style table. The style is
/// stored packed (`TerminalPackedStyle`, round B3 of brief T17): 14 bytes per run instead of 16.
struct TerminalStyleRun: Sendable, Equatable, BitwiseCopyable {
    /// First column of the run; columns are below `TerminalLimits.maxColumns`, so 16 bits are enough.
    var start: UInt16
    private var packedStyle: TerminalPackedStyle

    /// Byte offset of `start` in a run (`TerminalScrollbackLineData` reads it without unpacking the style).
    static let startOffset = MemoryLayout<TerminalStyleRun>.offset(of: \TerminalStyleRun.start) ?? 0

    init(start: UInt16, style: TerminalStyle) {
        self.start = start
        packedStyle = TerminalPackedStyle(style)
    }

    /// True when the style has no underline colour (the run then fits `TerminalCompactStyleRun`).
    var hasDefaultUnderlineColor: Bool {
        packedStyle.hasDefaultUnderlineColor
    }

    var style: TerminalStyle {
        get { packedStyle.style }
        set { packedStyle = TerminalPackedStyle(newValue) }
    }
}
