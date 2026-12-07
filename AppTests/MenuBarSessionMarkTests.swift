import AppKit
@testable import Kite
import Testing

/// POL1, POL2 (ADR 2026-11-24): each agent has its own mark, from one source (`TerminalAgentKind.markSymbol`) for the
/// menu bar row and the terminal pill; Codex no longer borrows Claude Code's sparkle, and its glyph is a system
/// symbol that exists.
@MainActor
struct MenuBarSessionMarkTests {
    @Test func eachAgentHasItsOwnExistingSymbol() {
        let symbols = TerminalAgentKind.allCases.map(\.markSymbol)
        #expect(TerminalAgentKind.claude.markSymbol == SymbolName.claudeSparkle)
        #expect(TerminalAgentKind.codex.markSymbol == SymbolName.codexMark)
        #expect(Set(symbols).count == symbols.count)
        for symbol in symbols {
            #expect(NSImage(systemSymbolName: symbol, accessibilityDescription: nil) != nil, "\(symbol)")
        }
    }

    /// The "working" ring goes around each mark, never through it: the glyph's corners are inside the ring's line.
    @Test(arguments: [
        (TerminalAgentKind.claude, Layout.terminalPillClaudeGlyphSize), (.codex, Layout.menuBarCodexGlyphSize),
    ])
    func theRingClearsTheMark(agent: TerminalAgentKind, size: ScalableLength) throws {
        let symbol = try #require(NSImage(systemSymbolName: agent.markSymbol, accessibilityDescription: nil))
        let configuration = NSImage.SymbolConfiguration(pointSize: size.base, weight: .regular)
        let glyph = try #require(symbol.withSymbolConfiguration(configuration)).alignmentRect
        let inner = (Layout.menuBarMarkRingSize.base - Layout.terminalPillWorkingRingLineWidth.base) / 2
        #expect(glyph.width / 2 < inner, "\(agent): \(glyph.size)")
        #expect(Layout.menuBarMarkRingSize.base <= Layout.menuBarMarkColumnWidth.base)
    }
}
