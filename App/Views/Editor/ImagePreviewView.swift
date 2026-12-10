import SwiftUI

/// An image tab (FR-EDIT-38): the toolbar (size info, zoom) over the image, fitted to the area by default, on a
/// checkerboard that shows transparency in light and dark; scrolls, with scrollers shown, and pans on drag when zoomed
/// past the area (UX2-57). Pinching zooms within the zoom steps' range. Read-only: nothing here edits or saves.
struct ImagePreviewView: View {
    let image: ImagePreviewViewModel

    @Environment(\.palette) private var palette
    @State private var area: CGSize = .zero

    var body: some View {
        VStack(spacing: 0) {
            ImagePreviewToolbar(image: image, area: area)
            Rectangle()
                .fill(palette.separator)
                .frame(height: Layout.markdownHairline)
            GeometryReader { geometry in
                canvas(in: geometry.size)
                    .onAppear { area = Self.fitArea(geometry.size) }
                    .onChange(of: geometry.size) { _, size in
                        area = Self.fitArea(size)
                    }
            }
        }
        .background(palette.contentBackground)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Text("preview.image.label", tableName: "Preview"))
        .accessibilityValue(Text(verbatim: image.url.lastPathComponent))
    }

    /// The area the image fits into: the view without the padding on each side.
    static func fitArea(_ size: CGSize) -> CGSize {
        let padding = Layout.imagePreviewPadding * 2
        return CGSize(width: max(0, size.width - padding), height: max(0, size.height - padding))
    }

    /// The image in an AppKit scroll view whose scrollers show while the image is larger than the pane, and which
    /// pans on drag (UX2-57). The hosted content gets the theme's palette, which does not cross into AppKit.
    private func canvas(in size: CGSize) -> some View {
        let scale = image.scale(in: Self.fitArea(size))
        let shown = CGSize(width: image.imageSize.width * scale, height: image.imageSize.height * scale)
        let padding = Layout.imagePreviewPadding * 2
        let extent = CGSize(width: shown.width + padding, height: shown.height + padding)
        let content = Image(decorative: image.image.image, scale: 1)
            .resizable()
            .interpolation(scale > 1 ? .none : .high)
            .frame(width: shown.width, height: shown.height)
            .background(backdrop(for: shown))
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .environment(\.palette, palette)
        return ImagePanView(extent: extent, onMagnify: magnify, content: content)
    }

    /// A pinch step: scales the shown zoom by `factor`, within the zoom steps' range.
    private func magnify(by factor: Double) {
        image.magnify(by: factor, in: area)
    }

    /// The checkerboard behind the image; a plain neutral fill above `Limits.imagePreviewCheckerboardMaxArea`, where
    /// drawing the squares would need a very large layer.
    @ViewBuilder private func backdrop(for shown: CGSize) -> some View {
        if Double(shown.width * shown.height) <= Limits.imagePreviewCheckerboardMaxArea {
            CheckerboardView()
        } else {
            palette.cardBackground
        }
    }
}
