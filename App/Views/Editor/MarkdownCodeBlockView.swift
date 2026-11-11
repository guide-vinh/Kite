import SwiftUI

/// A code block: the text verbatim in the editor font, on the card color with a hairline border; long lines scroll
/// sideways instead of wrapping.
struct MarkdownCodeBlockView: View {
    let text: String
    let codeFont: Font

    @Environment(\.palette) private var palette
    @Environment(\.uiScale) private var scale

    var body: some View {
        ScrollView(.horizontal) {
            Text(verbatim: text)
                .font(codeFont)
                .foregroundStyle(palette.label)
                .fixedSize(horizontal: true, vertical: true)
                .padding(scale.length(Layout.markdownCodePadding))
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(palette.cardBackground, in: RoundedRectangle(cornerRadius: Layout.markdownCodeCornerRadius))
        .overlay(
            RoundedRectangle(cornerRadius: Layout.markdownCodeCornerRadius)
                .strokeBorder(palette.separator, lineWidth: Layout.markdownHairline)
        )
    }
}
