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
}
