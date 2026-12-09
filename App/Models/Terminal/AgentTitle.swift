import Foundation

/// An AI agent tab's terminal title split into its leading status glyph and a clean name (step 52). Claude Code puts a
/// glyph before its title ("✳ Hub" while idle, "◐ fix the login" / "◑ …" while it works); Codex may lead with a
/// spinner (braille, or ◐◓◑◒). Pure.
struct AgentTitle: Sendable, Equatable {
    /// What the leading glyph says.
    enum Glyph: Sendable, Equatable {
        case busy
        case idle
    }

    /// Claude Code's "working" glyphs (they alternate while it works).
    static let claudeBusyGlyphs: Set<Character> = ["◐", "◑"]
    /// Claude Code's "idle" glyph.
    static let claudeIdleGlyphs: Set<Character> = ["✳"]
    /// A quarter-circle spinner (Codex and other CLIs).
    static let circleSpinnerGlyphs: Set<Character> = ["◐", "◓", "◑", "◒"]
    /// The braille block (U+2801…U+28FF; U+2800 is the blank pattern) that dot spinners turn through.
    static let brailleSpinnerScalars: ClosedRange<Unicode.Scalar> = "\u{2801}" ... "\u{28FF}"

    /// The title without its glyph and the spaces around it; the fallback when nothing else is left.
    let name: String
    /// The leading glyph's meaning; `nil` when the title has none.
    let glyph: Glyph?

    /// - Parameter fallback: the name for a title that is only a glyph (or empty): the tab's `claudeSessionName`,
    ///   else the agent's name.
    init(title: String, fallback: String) {
        let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
        let glyph = trimmed.first.flatMap(Self.glyph(of:))
        let rest = glyph == nil ? trimmed : String(trimmed.dropFirst()).trimmingCharacters(in: .whitespacesAndNewlines)
        self.glyph = glyph
        name = rest.isEmpty ? fallback : rest
    }

    static func glyph(of character: Character) -> Glyph? {
        if claudeIdleGlyphs.contains(character) {
            return .idle
        }
        if claudeBusyGlyphs.contains(character) || circleSpinnerGlyphs.contains(character) {
            return .busy
        }
        let scalars = character.unicodeScalars
        if scalars.count == 1, let scalar = scalars.first, brailleSpinnerScalars.contains(scalar) {
            return .busy
        }
        return nil
    }
}
