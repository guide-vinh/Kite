import AppKit
import Foundation

/// What one terminal panel keeps for its password prompt checks (FR-TERM-88, `TerminalTabsViewModel+SecureInput`):
/// the app-wide coordinator, the pending check and the tab it requested secure input for.
@MainActor
final class TerminalSecretPromptWatch {
    /// The app-wide owner of secure input; `nil` (tests that do not connect one): nothing is checked.
    var coordinator: TerminalSecureInputCoordinator?
    /// The next check (after output or typing, or the poll while at a prompt); replaced by each newer one.
    var check: Task<Void, Never>?
    /// The tab this panel requested secure input for; `nil` when none.
    var requestedTabID: UUID?
    /// Whether `view` is in the key window; replaced in tests (their views are in no window).
    var isInKeyWindow: @MainActor (NSView) -> Bool = { $0.window?.isKeyWindow == true }
}
