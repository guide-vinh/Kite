import CoreGraphics

/// How the main area shows a Markdown tab with its preview on (pure): the editor and the preview side by side when
/// each gets at least `Layout.markdownPreviewMinPaneWidth` (scaled with the UI text size), otherwise the preview
/// alone (the minimum window: View > Markdown Preview again brings the editor back).
enum MarkdownPreviewLayout: Equatable, Sendable {
    case sideBySide
    case previewOnly

    init(width: CGFloat, scale: UIScale) {
        let minimum = scale.length(Layout.markdownPreviewMinPaneWidth) * 2 + Layout.markdownHairline
        self = width >= minimum ? .sideBySide : .previewOnly
    }
}
