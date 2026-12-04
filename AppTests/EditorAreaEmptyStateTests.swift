@testable import Kite
import Testing

/// Audit 0.1.10 D6: with nothing open, the editor area offers a terminal while the terminals are tabs there.
struct EditorAreaEmptyStateTests {
    @Test func theEditorAreaOffersATerminalInTabsMode() {
        #expect(EditorAreaEmptyState.resolve(terminalsAsTabs: true) == .noTerminal)
        #expect(EditorAreaEmptyState.resolve(terminalsAsTabs: false) == .noFile)
    }
}
