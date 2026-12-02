import CoreGraphics
import SwiftUI

/// The picture the README's image viewer shows (brief RELREADME): a plain drawing of an invented notes app's list, as
/// an agent's screenshot of its own work would look. Drawn with SwiftUI's `ImageRenderer`; light or dark by `dark`.
@MainActor
struct ReadmeMockScreen: View {
    private static let notes = [
        ("Trip to the coast", "Pack the tide tables and the blue jacket."),
        ("Reading list", "Three novels and the bird guide."),
        ("Garden plan", "Tomatoes by the fence, herbs in pots."),
        ("Recipe: lentil soup", "Cumin first, then the onions."),
    ]
    private static let corner: CGFloat = 18
    private static let rowSpacing: CGFloat = 16
    private static let padding: CGFloat = 44
    private static let titleSize: CGFloat = 52
    private static let rowTitleSize: CGFloat = 30
    private static let rowBodySize: CGFloat = 24
    private static let searchHeight: CGFloat = 64

    let dark: Bool

    /// The drawing at `size` points, scale 1.
    static func image(dark: Bool, size: CGSize) -> CGImage? {
        let renderer = ImageRenderer(content: ReadmeMockScreen(dark: dark).frame(
            width: size.width,
            height: size.height
        ))
        renderer.scale = 1
        return renderer.cgImage
    }

    private var background: Color {
        dark ? Color(white: 0.11) : Color(white: 0.97)
    }

    private var card: Color {
        dark ? Color(white: 0.18) : .white
    }

    private var primary: Color {
        dark ? .white : Color(white: 0.1)
    }

    private var secondary: Color {
        dark ? Color(white: 0.65) : Color(white: 0.42)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Self.rowSpacing) {
            Text(verbatim: "Notes").font(.system(size: Self.titleSize, weight: .bold)).foregroundStyle(primary)
            RoundedRectangle(cornerRadius: Self.corner).fill(card)
                .frame(height: Self.searchHeight)
                .overlay(alignment: .leading) {
                    Text(verbatim: "Search notes").font(.system(size: Self.rowBodySize)).foregroundStyle(secondary)
                        .padding(.leading, Self.rowSpacing * 2)
                }
            ForEach(Self.notes, id: \.0) { title, body in
                VStack(alignment: .leading, spacing: Self.rowSpacing / 2) {
                    Text(verbatim: title).font(.system(size: Self.rowTitleSize, weight: .semibold))
                        .foregroundStyle(primary)
                    Text(verbatim: body).font(.system(size: Self.rowBodySize)).foregroundStyle(secondary)
                }
                .padding(Self.rowSpacing * 1.5)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(RoundedRectangle(cornerRadius: Self.corner).fill(card))
            }
            Spacer(minLength: 0)
        }
        .padding(Self.padding)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(background)
    }
}
