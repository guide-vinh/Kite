import AppKit
import Foundation

/// What one terminal panel keeps for its password prompt checks (FR-TERM-88; Kite:
/// `TerminalTabsViewModel+SecureInput`): the app-wide coordinator, the pending check and the terminal it requested
/// secure input for.
@MainActor
public final class TerminalSecretPromptWatch {
    /// The app-wide owner of secure input; `nil` (tests that do not connect one): nothing is checked.
    public var coordinator: TerminalSecureInputCoordinator?
    /// The next check (after output or typing, or the poll while at a prompt); replaced by each newer one.
    public var check: Task<Void, Never>?
    /// The terminal this panel requested secure input for; `nil` when none.
    public var requestedTabID: UUID?
    /// Whether `view` is in the key window; replaced in tests (their views are in no window).
    public var isInKeyWindow: @MainActor (NSView) -> Bool = { $0.window?.isKeyWindow == true }

    /// An empty watch: no coordinator, no check, no request.
    public init() {}
}
