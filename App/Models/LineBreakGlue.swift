import Foundation

/// Keeps a run of text on one line when it wraps (brief 43 Peer 5 item 1: the watcher banner split its path after
/// "“/"): a WORD JOINER (U+2060, invisible, zero width) at both ends of the run and between each two of its
/// characters forbids every line break inside it and next to it (Unicode line breaking, UAX #14 rule LB11), so the
/// layout moves the whole run to the next line instead. A run wider than a whole line can still be broken by the
/// layout, which has no other choice. Pure (`WatchBannerPathWrapTests`).
enum LineBreakGlue {
    /// U+2060 WORD JOINER.
    static let wordJoiner = "\u{2060}"

    /// `text` with a word joiner before, after and between each two characters (grapheme clusters).
    static func glued(_ text: String) -> String {
        guard !text.isEmpty else {
            return text
        }
        return wordJoiner + text.map(String.init).joined(separator: wordJoiner) + wordJoiner
    }

    /// `text` without word joiners: what `glued` was given.
    static func unglued(_ text: String) -> String {
        text.replacingOccurrences(of: wordJoiner, with: "")
    }
}
