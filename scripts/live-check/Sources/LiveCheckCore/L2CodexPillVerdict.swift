import Foundation

/// L2.ai.codexPill's decision. AX says which agent a pill's mark stands for (its label, `terminal.tab.codex` "Codex
/// running") but not which glyph is drawn: the mark is one AX element with a label only
/// (`.accessibilityElement(children: .ignore)` in `TerminalTabButton.mark`) and the pill combines its children. So the
/// glyph is judged on the window screenshot: the Codex pill's mark against the Claude pill's mark, both pills not
/// selected. The same ink shape means the Codex tab shows Claude Code's sparkle.
public enum L2CodexPillVerdict: Sendable, Equatable {
    /// The Codex pill says Codex and draws a glyph of its own.
    case codexMark(overlap: Double)
    /// The Codex pill draws the same glyph as the Claude pill: Claude Code's sparkle.
    case claudeSparkle(overlap: Double)
    /// The Codex pill's texts do not say "Codex running".
    case codexLabelMissing(seen: String)
    /// No comparison: the Claude pill is not marked, or a mark box shows no glyph or could not be cropped.
    case unreadable(String)

    public var passed: Bool {
        if case .codexMark = self {
            return true
        }
        return false
    }

    /// Decides from both pills' AX texts and the glyphs cut from their mark boxes (`nil`: not cropped).
    public static func decide(
        claudeTexts: [String], codexTexts: [String], claude: L2PillGlyph?, codex: L2PillGlyph?
    ) -> L2CodexPillVerdict {
        guard codexTexts.contains(where: { $0.contains(L2PillMarkLabels.codex) }) else {
            return .codexLabelMissing(seen: codexTexts.joined(separator: " | "))
        }
        guard claudeTexts.contains(where: { $0.contains(L2PillMarkLabels.claude) }) else {
            return .unreadable("the reference pill is not marked \"\(L2PillMarkLabels.claude)\": "
                + claudeTexts.joined(separator: " | "))
        }
        guard let claude, let codex else { return .unreadable("a mark box is outside the screenshot") }
        guard claude.hasGlyph, codex.hasGlyph else {
            return .unreadable("no glyph drawn (ink pixels: Claude \(claude.inkCount), Codex \(codex.inkCount))")
        }
        let overlap = codex.overlap(with: claude)
        return overlap >= Limits.pillSameGlyphOverlap ? .claudeSparkle(overlap: overlap) : .codexMark(overlap: overlap)
    }

    /// What was found against what is expected, for the verdict and the readout.
    public var summary: String {
        let expected = "expected the Codex mark (a glyph of its own, e.g. \(L2PillMarkLabels.codexSymbol) as the menu "
            + "bar rows draw it)"
        switch self {
        case let .codexMark(overlap):
            return "found a glyph of its own (overlap with the Claude pill's sparkle \(Self.format(overlap)) < "
                + "\(Self.format(Limits.pillSameGlyphOverlap))); \(expected)"
        case let .claudeSparkle(overlap):
            return "found Claude Code's sparkle (\(L2PillMarkLabels.claudeSymbol)): the Codex pill's mark matches the "
                + "Claude pill's, overlap \(Self.format(overlap)) ≥ \(Self.format(Limits.pillSameGlyphOverlap)); "
                + expected
        case let .codexLabelMissing(seen):
            return "the Codex pill's texts lack \"\(L2PillMarkLabels.codex)\": \(seen.isEmpty ? "none" : seen)"
        case let .unreadable(reason):
            return "not compared: \(reason)"
        }
    }

    private static func format(_ value: Double) -> String {
        String(format: "%.2f", value)
    }
}
