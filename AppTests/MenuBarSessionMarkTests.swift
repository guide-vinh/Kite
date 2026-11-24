import AppKit
@testable import Kite
import Testing

/// POL1 (ADR 2026-11-24): each agent's menu bar row has its own mark; Codex no longer borrows Claude Code's sparkle,
/// and its glyph is a system symbol that exists.
@MainActor
struct MenuBarSessionMarkTests {
    @Test func eachAgentHasItsOwnExistingSymbol() {
        let symbols = TerminalAgentKind.allCases.map(MenuBarSessionMark.symbol(for:))
        #expect(MenuBarSessionMark.symbol(for: .claude) == SymbolName.claudeSparkle)
        #expect(MenuBarSessionMark.symbol(for: .codex) == SymbolName.menuBarCodex)
        #expect(Set(symbols).count == symbols.count)
        for symbol in symbols {
            #expect(NSImage(systemSymbolName: symbol, accessibilityDescription: nil) != nil, "\(symbol)")
        }
    }
}
