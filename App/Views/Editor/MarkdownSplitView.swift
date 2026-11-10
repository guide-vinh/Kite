import SwiftUI

/// A Markdown tab (FR-EDIT-35): the editor alone while the preview is off; with the preview on, the editor leading and
/// the preview trailing, split evenly with a hairline between them, when the main area gives each at least the minimum
/// pane width (`MarkdownPreviewLayout`); in a narrower area the preview alone.
///
/// The editor stays at the same place in the view tree whether the preview is on or off, so turning the preview on or
/// off beside it keeps the same editor (its keyboard focus, selection and scroll position) instead of building a new
/// one.
struct MarkdownSplitView<Editor: View>: View {
    let preview: MarkdownPreviewViewModel?
    @ViewBuilder let editor: () -> Editor

    @Environment(\.palette) private var palette
    @Environment(\.uiScale) private var scale

    var body: some View {
        GeometryReader { geometry in
            let layout = preview.map { _ in MarkdownPreviewLayout(width: geometry.size.width, scale: scale) }
            HStack(spacing: 0) {
                if layout != .previewOnly {
                    editor()
                        .frame(maxWidth: .infinity)
                }
                if let preview, let layout {
                    if layout == .sideBySide {
                        Rectangle()
                            .fill(palette.separator)
                            .frame(width: Layout.markdownHairline)
                    }
                    MarkdownPreviewView(preview: preview)
                        .frame(maxWidth: .infinity)
                }
            }
        }
    }
}
