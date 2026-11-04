/// Size limits for text that programs in the terminal control (CLAUDE.md §4: no inline numbers).
public enum TerminalKitLimits {
    /// Longest window title (OSC 0 / 2) kept, in characters (grapheme clusters) after sanitizing. Longer titles are
    /// cut at a cluster boundary. Long enough for any real title; keeps a tab from holding a huge string.
    public static let maxTitleLength = 256
    /// Longest link opened on ⌘-click, in **UTF-8 bytes**. Longer links are ignored, never truncated. 2048 is the
    /// common practical URL limit; nothing a user means to click is longer.
    public static let maxLinkLength = 2048
}
