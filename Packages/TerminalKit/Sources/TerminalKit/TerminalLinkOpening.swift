import Foundation

/// Opens a link the user ⌘-clicked in the terminal, after `TerminalLinkPolicy` allowed it.
@MainActor
public protocol TerminalLinkOpening {
    func open(_ url: URL)
}
