import AppKit

/// `DefaultAppOpening` backed by `NSWorkspace.open(_:)`.
struct WorkspaceDefaultAppOpener: DefaultAppOpening {
    @MainActor
    func open(_ url: URL) -> Bool {
        NSWorkspace.shared.open(url)
    }
}
