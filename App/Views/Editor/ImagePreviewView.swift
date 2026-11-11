import SwiftUI

/// An image tab (FR-EDIT-38): the toolbar (size info, zoom) over the image, fitted to the area by default, on a
/// checkerboard that shows transparency in light and dark; scrolls when zoomed past the area. Pinching zooms within
/// the zoom steps' range. Read-only: nothing here edits or saves.
struct ImagePreviewView: View {
    let image: ImagePreviewViewModel

    @Environment(\.palette) private var palette
    @State private var area: CGSize = .zero
    /// The scale when the current pinch began; `nil` between pinches.
    @State private var pinchBase: Double?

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

    private func canvas(in size: CGSize) -> some View {
        let scale = image.scale(in: Self.fitArea(size))
        let shown = CGSize(width: image.imageSize.width * scale, height: image.imageSize.height * scale)
        return ScrollView([.horizontal, .vertical]) {
            Image(decorative: image.image.image, scale: 1)
                .resizable()
                .interpolation(scale > 1 ? .none : .high)
                .frame(width: shown.width, height: shown.height)
                .background(backdrop(for: shown))
                .padding(Layout.imagePreviewPadding)
                .frame(minWidth: size.width, minHeight: size.height)
        }
        .gesture(pinch)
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

    private var pinch: some Gesture {
        MagnifyGesture()
            .onChanged { value in
                let base = pinchBase ?? image.scale(in: area)
                pinchBase = base
                image.magnify(by: base * Double(value.magnification) / image.scale(in: area), in: area)
            }
            .onEnded { _ in
                pinchBase = nil
            }
    }
}
