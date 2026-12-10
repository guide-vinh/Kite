import SwiftUI

/// The neutral checkerboard behind an image, so transparent pixels read as transparent: squares of the content
/// background and the separator color, which follow the theme in light and dark.
struct CheckerboardView: View {
    @Environment(\.palette) private var palette

    var body: some View {
        Canvas { context, size in
            let side = Layout.imagePreviewCheckerSize
            context.fill(Path(CGRect(origin: .zero, size: size)), with: .color(palette.contentBackground))
            var squares = Path()
            let columns = Int((size.width / side).rounded(.up))
            let rows = Int((size.height / side).rounded(.up))
            for row in 0 ..< rows {
                for column in 0 ..< columns where (row + column).isMultiple(of: 2) {
                    squares.addRect(CGRect(
                        x: CGFloat(column) * side,
                        y: CGFloat(row) * side,
                        width: side,
                        height: side
                    ))
                }
            }
            context.fill(squares, with: .color(palette.separator))
        }
        .accessibilityHidden(true)
    }
}
