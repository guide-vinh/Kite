/// Cleans a window title (OSC 0 / 2) set by a program in the terminal before Kite shows it.
///
/// Removes every Unicode scalar of general category Control (C0, DEL, C1) and the bidirectional controls that can
/// make a title render differently from its content (U+061C, U+200E, U+200F, U+202A–U+202E, U+2066–U+2069). Then caps
/// the result at `TerminalKitLimits.maxTitleLength` characters (grapheme clusters), never splitting a cluster.
public enum TerminalTitleSanitizer {
    /// Arabic letter mark, left-to-right / right-to-left marks, embeddings and overrides, isolates.
    private static let bidiControls: Set<UInt32> = [
        0x061C, 0x200E, 0x200F,
        0x202A, 0x202B, 0x202C, 0x202D, 0x202E,
        0x2066, 0x2067, 0x2068, 0x2069,
    ]

    /// The sanitized title; empty when nothing printable is left.
    public static func sanitize(_ title: String) -> String {
        var kept = String.UnicodeScalarView()
        kept.append(contentsOf: title.unicodeScalars.filter { !isRemoved($0) })
        let cleaned = String(kept)
        guard cleaned.count > TerminalKitLimits.maxTitleLength else {
            return cleaned
        }
        return String(cleaned.prefix(TerminalKitLimits.maxTitleLength))
    }

    private static func isRemoved(_ scalar: Unicode.Scalar) -> Bool {
        scalar.properties.generalCategory == .control || bidiControls.contains(scalar.value)
    }
}
