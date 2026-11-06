import Foundation

/// Makes a program's title safe to show (OSC 0 / 2, TE-SEC-04, ADR 0031 D9). Pure.
///
/// In this order: removes every scalar of general category Control (C0, DEL, C1) and the bidi controls U+061C,
/// U+200E, U+200F, U+202A–U+202E and U+2066–U+2069; collapses each run of whitespace (Unicode `White_Space`) to one
/// space and trims both ends; keeps at most `TerminalLimits.maxTitleLength` characters (grapheme clusters, so a
/// cluster is never split), dropping a space the cut leaves at the end. An empty result means "no title".
public enum OSCTitleSanitizer {
    private static let bidiControls: Set<UInt32> = [0x061C, 0x200E, 0x200F]
    private static let bidiControlRanges: [ClosedRange<UInt32>] = [0x202A ... 0x202E, 0x2066 ... 0x2069]
    private static let space: Unicode.Scalar = " "

    public static func sanitize(_ title: String) -> String {
        var collapsed = String.UnicodeScalarView()
        var pendingSpace = false
        for scalar in title.unicodeScalars where !isRemoved(scalar) {
            if scalar.properties.isWhitespace {
                pendingSpace = true
                continue
            }
            if pendingSpace, !collapsed.isEmpty {
                collapsed.append(space)
            }
            pendingSpace = false
            collapsed.append(scalar)
        }
        let capped = String(String(collapsed).prefix(TerminalLimits.maxTitleLength))
        return capped.hasSuffix(String(space)) ? String(capped.dropLast()) : capped
    }

    /// `text` without the scalars `sanitize(_:)` removes (C0, DEL, C1 and the bidi controls), nothing else changed:
    /// for host text built from names a program or the file system chose (a spawn-failure message, foreground
    /// process names; brief T18 fix round 1), so it can neither drive the parser nor reorder what is shown.
    public static func removingControls(_ text: String) -> String {
        var kept = String.UnicodeScalarView()
        kept.append(contentsOf: text.unicodeScalars.filter { !isRemoved($0) })
        return String(kept)
    }

    /// True for the scalars the sanitizer removes (controls and bidi controls).
    static func isRemoved(_ scalar: Unicode.Scalar) -> Bool {
        if scalar.properties.generalCategory == .control || bidiControls.contains(scalar.value) {
            return true
        }
        return bidiControlRanges.contains { $0.contains(scalar.value) }
    }
}
