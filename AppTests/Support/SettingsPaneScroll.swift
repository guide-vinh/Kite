import AppKit
import Testing

/// Scrolls a rendered Settings pane, so a render can show the rows below the window's height (the AI agents group sits
/// at the end of General).
@MainActor
enum SettingsPaneScroll {
    /// Scrolls the Settings pane in `window` to its last row, after the pane has settled.
    static func toTheEnd(of window: NSWindow) async throws {
        try await Task.sleep(for: SnapshotRenderer.settleTime)
        window.layoutIfNeeded()
        let scrollView = try #require(FirstClickProbe.view(of: NSScrollView.self, under: window.contentView) {
            ($0.documentView?.bounds.height ?? 0) > 0
        })
        let document = try #require(scrollView.documentView)
        let visible = scrollView.documentVisibleRect
        let end = document.isFlipped ? max(0, document.bounds.height - visible.height) : 0
        scrollView.contentView.scroll(to: NSPoint(x: 0, y: end))
        scrollView.reflectScrolledClipView(scrollView.contentView)
    }
}
