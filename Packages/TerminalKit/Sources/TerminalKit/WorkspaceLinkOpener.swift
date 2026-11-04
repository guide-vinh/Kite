import AppKit

/// Opens a link with its default handler via `NSWorkspace`. Only reached with an `http` / `https` URL that
/// `TerminalLinkPolicy` allowed on a ⌘-click.
@MainActor
public struct WorkspaceLinkOpener: TerminalLinkOpening {
    public init() {}

    public func open(_ url: URL) {
        NSWorkspace.shared.open(url)
    }
}
