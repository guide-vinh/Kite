import Foundation

/// Hard limits that keep the emulator core bounded against hostile or broken output (CLAUDE.md §4).
public enum TerminalLimits {
    private static let bytesPerKiB = 1024

    /// Most parameters kept in one CSI/DCS sequence (ADR 0031 D3).
    public static let maxParameters: Int = 32
    /// Largest value a single parameter is clamped to (ADR 0031 D3).
    public static let maxParameterValue: Int = 65535
    /// Most intermediate bytes kept in one escape/CSI/DCS sequence (ADR 0031 D3).
    public static let maxIntermediates: Int = 4
    /// Largest OSC payload in bytes, 4 KiB (ADR 0031 D3).
    public static let maxOSCPayloadBytes: Int = 4 * bytesPerKiB
    /// Largest OSC 8 hyperlink URI in bytes, 2 KiB (ADR 0031 D3).
    public static let maxHyperlinkURIBytes: Int = 2 * bytesPerKiB
    /// Largest DCS payload in bytes, 4 KiB; the rest is ignored to its end (ADR 0031 D3).
    public static let maxDCSPayloadBytes: Int = 4 * bytesPerKiB
    /// Most columns a screen has; larger sizes are clamped (brief T4, bounds the grid's memory).
    public static let maxColumns: Int = 1024
    /// Most rows a screen has; larger sizes are clamped (brief T4, bounds the grid's memory).
    public static let maxRows: Int = 512
    /// Most Unicode scalars stored in one cell cluster (ADR 0031 D4).
    public static let maxScalarsPerCell: Int = 8
    /// Scrollback memory cap per session in bytes, 64 MiB (ADR 0031 D4, DECISIONS 2026-11-04 Q1).
    public static let maxScrollbackBytes: Int = 64 * bytesPerKiB * bytesPerKiB
    /// Most distinct styles interned per emulator, including the default; when full, unused styles are compacted
    /// away and a new style that still does not fit is drawn with the default style (brief T6, TE-SEC-06).
    public static let maxStyles: Int = 65536
    /// Longest window title kept after sanitising, in characters (ADR 0031 D9).
    public static let maxTitleLength: Int = 256
    /// Most OSC 8 hyperlinks kept per session; the oldest unused are evicted (ADR 0031 D9).
    public static let maxHyperlinks: Int = 4096
    /// Reply bytes held for the PTY until the host takes them, 64 KiB (brief T7, TE-SEC-06). The longest reply
    /// (DECRQSS for a style with every attribute and three RGB colours) is under 100 bytes, so this holds over 600
    /// replies; the host drains the buffer after every read, so only a flood of queries in one read reaches it. A
    /// reply that does not fit is dropped whole and counted.
    public static let maxPendingReplyBytes: Int = 64 * bytesPerKiB
    /// Longest XTVERSION name and version, each, in characters after filtering (brief T7).
    public static let maxIdentityFieldLength: Int = 64
}
