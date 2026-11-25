import Foundation

/// G9: findings of Send to Coordinator…'s sheet render, each judged from its render.
extension LayoutAuditException {
    static let g9: [LayoutAuditException] = [
        // HubHandoffSnapshotTests
        .accepted("handoff-sheet-*", .truncated, "# Kite handoff", G9Reason.filePreview),
    ]

    /// The reasons of `g9`, one per decision.
    enum G9Reason {
        static let filePreview = """
        Send to Coordinator sheet: the handoff file's text scrolls by design in a closed box capped at \
        `Layout.hubHandoffPreviewMaxHeight`; the render shows its top lines and the box's edge, the rest scrolls \
        (handoff-sheet renders, Medium light and Extra Large dark)
        """
    }
}
