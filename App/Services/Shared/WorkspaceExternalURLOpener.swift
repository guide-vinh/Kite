import AppKit
import CoreKit

/// `ExternalURLOpening` backed by `NSWorkspace.open(_:)`: the system's default browser or mail app opens the URL;
/// Kite itself loads nothing.
struct WorkspaceExternalURLOpener: ExternalURLOpening {
    @MainActor
    @discardableResult
    func open(_ url: URL) -> Bool {
        NSWorkspace.shared.open(url)
    }
}
