import Foundation

/// Opens a URL outside Kite, in the app the system chooses for it (the default browser for `http`/`https`, the mail
/// app for `mailto`). Callers ask the user first; the implementation never loads anything itself.
public protocol ExternalURLOpening: Sendable {
    /// Hands `url` to the system. Returns whether the system accepted it.
    @MainActor
    @discardableResult
    func open(_ url: URL) -> Bool
}
