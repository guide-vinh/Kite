import CoreGraphics

/// Tells a test where the commit area's controls are, so it can click them for real.
@MainActor
final class CommitControlProbe {
    enum Control: Hashable, Sendable {
        case amendToggle, commitButton, failureDismiss, failureEdit, cardCancel, cardAmend, emptyStateAction
    }

    /// Frames in the window's SwiftUI space: from its top left.
    private(set) var frames: [Control: CGRect] = [:]

    func placed(_ control: Control, frame: CGRect) {
        frames[control] = frame
    }
}
