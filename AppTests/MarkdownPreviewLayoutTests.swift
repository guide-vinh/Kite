import CoreGraphics
@testable import Kite
import Testing

/// `MarkdownPreviewLayout`: side by side from twice the minimum pane width (scaled) plus the divider, otherwise the
/// preview alone; the main area at the minimum window width shows the preview alone.
struct MarkdownPreviewLayoutTests {
    @Test(arguments: UITextSize.allCases)
    func theThresholdIsTwoScaledPanes(size: UITextSize) {
        let scale = size.scale
        let threshold = scale.length(Layout.markdownPreviewMinPaneWidth) * 2 + Layout.markdownHairline
        #expect(MarkdownPreviewLayout(width: threshold, scale: scale) == .sideBySide)
        #expect(MarkdownPreviewLayout(width: threshold - 1, scale: scale) == .previewOnly)
    }

    @Test func theMinimumWindowShowsThePreviewAlone() {
        // The main area of the minimum window: the window less the sidebar at its minimum width.
        let mainArea = Layout.windowMinWidth.base - Layout.sidebarMinWidth
        #expect(MarkdownPreviewLayout(width: mainArea, scale: .medium) == .previewOnly)
        #expect(MarkdownPreviewLayout(width: 1200, scale: .medium) == .sideBySide)
    }
}
