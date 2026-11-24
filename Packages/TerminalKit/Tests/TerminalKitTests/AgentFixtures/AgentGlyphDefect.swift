/// One group of glyph defects measured by `AgentGlyphTests` (step 50 X1b), listed in `AgentKnownIssues.glyphs`.
struct AgentGlyphDefect: Sendable {
    typealias Face = AgentGlyphFonts.Face

    let engine: AgentEngineKind
    let font: AgentGlyphTests.FontChoice
    let faces: [Face]
    let glyphs: [String]

    var keys: [AgentKnownIssues.Key] {
        faces.flatMap { face in
            glyphs.map { AgentKnownIssues.Key(engine, AgentGlyphCase.name(font: font, face: face, glyph: $0)) }
        }
    }
}

extension AgentKnownIssues {
    typealias Face = AgentGlyphFonts.Face

    static let resultCorner = "\u{23BF}"
    /// The spinner glyphs Zapf Dingbats draws (`✢ ✳ ✶ ✻ ✽`), whose ink is 1 to 2 points wider than the cell.
    static let dingbats = ["\u{2722}", "\u{2733}", "\u{2736}", "\u{273B}", "\u{273D}"]
    static let slanted: [Face] = [.italic, .boldItalic]

    /// What is left after step 50 X4 (FR-TERM-51): only SwiftTerm with the monospaced system font, where SwiftTerm
    /// derives the bold and italic faces with `NSFontManager.convert`, which drops Kite's cascade
    /// (`MacTerminalView.swift` `FontSet.init`, SwiftTerm v1.19.0; Kite cannot set those faces without patching it).
    static let glyphDefects: [AgentGlyphDefect] = [
        // The italic faces: the dingbats come from CoreText's Zapf Dingbats, 1 to 2 points wider than the cell.
        AgentGlyphDefect(engine: .swiftTerm, font: .system, faces: slanted, glyphs: dingbats),
        // Bold and italic: `⎿` from Hiragino, small and off the cell to the right.
        AgentGlyphDefect(engine: .swiftTerm, font: .system, faces: [.bold] + slanted, glyphs: [resultCorner]),
    ]
}
