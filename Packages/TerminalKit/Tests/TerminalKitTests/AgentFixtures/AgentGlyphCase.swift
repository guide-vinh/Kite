import CoreGraphics

/// Names and report lines of the glyph cases of `AgentGlyphTests` (step 50 X1b, A5).
enum AgentGlyphCase {
    /// `<font>-<face>-U+XXXX`, the key of `AgentKnownIssues.glyphs`.
    static func name(font: AgentGlyphTests.FontChoice, face: AgentGlyphFonts.Face, glyph: String) -> String {
        let code = glyph.unicodeScalars.first.map { String($0.value, radix: 16, uppercase: true) } ?? "?"
        return "\(font.rawValue)-\(face.rawValue)-U+\(code)"
    }

    /// One `KITE-AGENT glyph` line: the font, and the ink's edges relative to the cell's in device pixels (negative
    /// left / top and positive right / bottom are outside the cell).
    static func report(kind: AgentEngineKind, name: String, font: String, box: CGRect?, cell: CGRect) {
        var values: [String: Double] = ["inked": box == nil ? 0 : 1]
        if let box {
            values["left"] = Double(box.minX - cell.minX)
            values["right"] = Double(box.maxX - cell.maxX)
            values["top"] = Double(box.minY - cell.minY)
            values["bottom"] = Double(box.maxY - cell.maxY)
            values["ink-width"] = Double(box.width)
            values["cell-width"] = Double(cell.width)
        }
        AgentReport.line("glyph", ["engine": kind.rawValue, "case": name, "font": font], values)
    }
}
