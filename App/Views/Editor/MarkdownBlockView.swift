import EditorKit
import SwiftUI

/// One block of the Markdown preview: headings (level 1 and 2 with a rule under them, as GitHub draws them),
/// paragraphs, images, code, quotes, lists, tables and rules. Containers draw their blocks with this view again.
/// Colors come from the app theme (`\.palette`), sizes from the UI text size; code is in the editor font.
struct MarkdownBlockView: View {
    let block: MarkdownBlock
    let preview: MarkdownPreviewViewModel
    let codeFont: Font

    @Environment(\.palette) private var palette
    @Environment(\.uiScale) private var scale
    @Environment(\.locale) private var locale

    var body: some View {
        switch block {
        case let .heading(level, text, _):
            heading(level: level, text: text)
        case let .paragraph(text):
            inline(text)
                .uiFont(Typography.markdownBody)
        case let .images(images):
            VStack(alignment: .leading, spacing: scale.length(Layout.markdownListSpacing)) {
                ForEach(Array(images.enumerated()), id: \.offset) { _, image in
                    MarkdownImageView(image: image, preview: preview)
                }
            }
        case let .code(_, text):
            MarkdownCodeBlockView(text: text, codeFont: codeFont)
        case let .quote(blocks):
            MarkdownQuoteView(blocks: blocks, preview: preview, codeFont: codeFont)
        case let .list(list):
            MarkdownListView(list: list, preview: preview, codeFont: codeFont)
        case let .table(table):
            MarkdownTableView(table: table, preview: preview, codeFont: codeFont)
        case .rule:
            rule
        }
    }

    private func heading(level: Int, text: String) -> some View {
        VStack(alignment: .leading, spacing: scale.length(Layout.markdownListSpacing)) {
            inline(text)
                .uiFont(Typography.markdownHeading(level: level))
                .foregroundStyle(level == Typography.markdownHeadings.count ? palette.secondaryLabel : palette.label)
                .accessibilityAddTraits(.isHeader)
            if level <= Typography.markdownRuledHeadingLevel {
                rule
            }
        }
        .padding(.top, scale.length(Layout.markdownBlockSpacing))
    }

    private func inline(_ text: String) -> Text {
        Text(MarkdownInlineText.styled(
            preview.content.inlineText(text), codeFont: codeFont, secondaryColor: palette.secondaryLabel,
            bundle: LocalizedBundle.bundle(for: locale), locale: locale
        ))
    }

    private var rule: some View {
        Rectangle()
            .fill(palette.separator)
            .frame(height: Layout.markdownHairline)
            .frame(maxWidth: .infinity)
    }
}
