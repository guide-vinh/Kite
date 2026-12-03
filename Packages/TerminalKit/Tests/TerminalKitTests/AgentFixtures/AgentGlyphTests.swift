import AppKit
@testable import TerminalKit
import Testing

/// Step 50 X1b, A5: every agent glyph (`AgentTextFixture.agentGlyphs`) in the four faces, with the monospaced system
/// font and with Menlo, on each engine: the font that draws it (never a colour emoji font) and its ink, which must
/// stay inside its own cell (1 device pixel of tolerance for anti-aliasing). The glyphs are drawn on one screen, two
/// blank cells and one blank row apart, through each engine's real view at 2×. Measured defects on today's code are
/// known issues (`AgentKnownIssues.glyphs`), each listed in the report.
@MainActor
@Suite(.tags(.rendering), .runsRendering, .mainActorHeavy)
struct AgentGlyphTests {
    enum FontChoice: String, CaseIterable, Sendable {
        case system
        case menlo

        @MainActor var fontName: String {
            switch self {
            case .system: TerminalTestSupport.missingFontName
            case .menlo: AgentEngines.menloFontName
            }
        }
    }

    typealias Face = AgentGlyphFonts.Face

    /// Glyphs 5 columns apart and faces 3 rows apart, so a neighbour that spills up to 2 cells (a colour emoji)
    /// stays out of the 2-cell search window of the next glyph.
    static let columnStep = 5
    static let rowStep = 3
    static let columns = 2 + columnStep * AgentTextFixture.agentGlyphs.count
    static let rows = 2 + rowStep * Face.allCases.count
    static let searchCells: CGFloat = 2
    static let tolerancePixels: CGFloat = 1
    private static let hideCursor = AgentSequences.hideCursor

    private nonisolated static let pairs = AgentEngineKind.allCases.flatMap { kind in
        FontChoice.allCases.map { (kind, $0) }
    }

    private nonisolated static var hasMenlo: Bool {
        NSFont(name: AgentEngines.menloFontName, size: NSFont.systemFontSize) != nil
    }

    static func cell(glyph index: Int, face: Face) -> (row: Int, column: Int) {
        let faceIndex = Face.allCases.firstIndex(of: face) ?? 0
        return (1 + rowStep * faceIndex, 2 + columnStep * index)
    }

    /// Every glyph in every face, each at its own cell.
    static var screen: String {
        var text = hideCursor
        for face in Face.allCases {
            for (index, glyph) in AgentTextFixture.agentGlyphs.enumerated() {
                let cell = cell(glyph: index, face: face)
                text += AgentSequences.position(row: cell.row + 1, column: cell.column + 1)
                text += AgentSequences.csi + face.sgr + "m" + glyph + AgentSequences.resetStyle
            }
        }
        return text
    }

    private static func fontName(_ glyph: String, face: Face, engine: any AgentTestEngine) -> String {
        if let swiftTerm = engine as? SwiftTermAgentEngine {
            return AgentGlyphFonts.swiftTerm(glyph, face: face, font: swiftTerm.terminalView.font)
        }
        guard let kite = engine as? KiteAgentEngine else {
            return AgentGlyphFonts.none
        }
        return AgentGlyphFonts.kite(glyph, face: face, cache: kite.gridView.renderer.glyphs)
    }

    @Test(.enabled(if: hasMenlo, "The host lacks Menlo"), arguments: pairs)
    func glyphsComeFromATextFontAndStayInsideTheirCells(kind: AgentEngineKind, font: FontChoice) async throws {
        let engine = try AgentEngines.make(kind, columns: Self.columns, rows: Self.rows, fontName: font.fontName)
        engine.output(Self.screen)
        let rep = try engine.snapshot()
        try AgentRenderTests.write(rep, name: "agent-glyphs-\(kind.rawValue)-\(font.rawValue)-light@2x")
        let ink = AgentInk(rep)
        let scale = CGFloat(rep.pixelsWide) / engine.view.bounds.width
        let cellWidth = engine.cellSize.width * scale, cellHeight = engine.cellSize.height * scale
        for face in Face.allCases {
            await Task.yield() // Lets other main-actor work run between faces.
            for (index, glyph) in AgentTextFixture.agentGlyphs.enumerated() {
                let position = Self.cell(glyph: index, face: face)
                let cell = CGRect(
                    x: CGFloat(position.column) * cellWidth, y: CGFloat(position.row) * cellHeight,
                    width: cellWidth, height: cellHeight
                )
                let name = AgentGlyphCase.name(font: font, face: face, glyph: glyph)
                let found = Self.fontName(glyph, face: face, engine: engine)
                let box = ink.inkBox(in: cell.insetBy(dx: -Self.searchCells * cellWidth, dy: -cellHeight))
                AgentGlyphCase.report(kind: kind, name: name, font: found, box: box, cell: cell)
                withKnownIssue("\(kind) \(name): font \(found), ink \(String(describing: box)) in \(cell)") {
                    #expect(!AgentGlyphFonts.isColorEmoji(found))
                    guard let inked = box else {
                        Issue.record("no ink")
                        return
                    }
                    #expect(inked.minX >= cell.minX - Self.tolerancePixels)
                    #expect(inked.maxX <= cell.maxX + Self.tolerancePixels)
                    #expect(inked.minY >= cell.minY - Self.tolerancePixels)
                    #expect(inked.maxY <= cell.maxY + Self.tolerancePixels)
                } when: {
                    AgentKnownIssues.glyphs.contains(AgentKnownIssues.Key(kind, name))
                }
            }
        }
    }
}
