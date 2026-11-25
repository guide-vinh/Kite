import Foundation

/// Shows local files in the system's Quick Look panel (G11: an image path printed in the terminal). The panel is the
/// system's own; nothing is fetched and no file is launched.
public protocol QuickLookPresenting: Sendable {
    /// Shows `files` in the panel, starting at `index` (the panel's arrows step through the others).
    @MainActor
    func preview(_ files: [URL], at index: Int)
}
