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

    static let recordButton = "\u{23FA}"
    static let resultCorner = "\u{23BF}"
    static let blackCircle = "\u{25CF}"
    /// The spinner glyphs Zapf Dingbats draws (`✢ ✳ ✶ ✻ ✽`), whose ink is 1 to 2 points wider than the cell.
    static let dingbats = ["\u{2722}", "\u{2733}", "\u{2736}", "\u{273B}", "\u{273D}"]
    static let slanted: [Face] = [.italic, .boldItalic]

    static let glyphDefects: [AgentGlyphDefect] = [
        // Kite: `⏺` from Apple Color Emoji, two cells wide, in every face of both fonts.
        AgentGlyphDefect(engine: .kite, font: .system, faces: Face.allCases, glyphs: [recordButton]),
        AgentGlyphDefect(engine: .kite, font: .menlo, faces: Face.allCases, glyphs: [recordButton]),
        // Kite, system font: `✳` from Apple Color Emoji; `✢` wider than the cell.
        AgentGlyphDefect(engine: .kite, font: .system, faces: Face.allCases, glyphs: ["\u{2733}", "\u{2722}"]),
        // Kite, synthetic italic of the system font: `●` (Apple Symbols) slanted out of the cell.
        AgentGlyphDefect(engine: .kite, font: .system, faces: slanted, glyphs: [blackCircle]),
        // Both engines, Menlo italic faces: the dingbats lean out of the cell.
        AgentGlyphDefect(engine: .kite, font: .menlo, faces: slanted, glyphs: dingbats),
        AgentGlyphDefect(engine: .swiftTerm, font: .menlo, faces: slanted, glyphs: dingbats),
        // SwiftTerm, system font: the dingbats wider than the cell except in bold (another font there).
        AgentGlyphDefect(engine: .swiftTerm, font: .system, faces: [.regular] + slanted, glyphs: dingbats),
        // SwiftTerm, system font, bold and italic: `⎿` from Hiragino (the cascade is dropped), small and off the
        // cell to the right.
        AgentGlyphDefect(engine: .swiftTerm, font: .system, faces: [.bold] + slanted, glyphs: [resultCorner]),
    ]
}
