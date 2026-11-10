import EditorKit
import SwiftUI

/// A pipe table: a header row in semibold, body rows, hairline grid lines, each column aligned as its delimiter
/// cell says. A table wider than the preview scrolls sideways.
struct MarkdownTableView: View {
    let table: MarkdownTable
    let preview: MarkdownPreviewViewModel
    let codeFont: Font

    @Environment(\.palette) private var palette
    @Environment(\.uiScale) private var scale
    @Environment(\.locale) private var locale

    var body: some View {
        ScrollView(.horizontal) {
            Grid(alignment: .leading, horizontalSpacing: 0, verticalSpacing: 0) {
                row(table.header, font: Typography.markdownTableHeader)
                ForEach(Array(table.rows.enumerated()), id: \.offset) { _, cells in
                    line
                    row(cells, font: Typography.markdownBody)
                }
            }
            .overlay(Rectangle().strokeBorder(palette.separator, lineWidth: Layout.markdownHairline))
            .fixedSize(horizontal: true, vertical: true)
        }
    }

    private var line: some View {
        Rectangle()
            .fill(palette.separator)
            .frame(height: Layout.markdownHairline)
            .gridCellUnsizedAxes(.horizontal)
    }

    private func row(_ cells: [String], font: FontToken) -> some View {
        GridRow {
            ForEach(Array(cells.enumerated()), id: \.offset) { column, cell in
                Text(MarkdownInlineText.styled(
                    preview.content.inlineText(cell), codeFont: codeFont, secondaryColor: palette.secondaryLabel,
                    bundle: LocalizedBundle.bundle(for: locale), locale: locale
                ))
                .uiFont(font)
                .multilineTextAlignment(textAlignment(column))
                .padding(.horizontal, scale.length(Layout.markdownTableCellHorizontalPadding))
                .padding(.vertical, scale.length(Layout.markdownTableCellVerticalPadding))
                .gridColumnAlignment(alignment(column))
            }
        }
    }

    private func alignment(_ column: Int) -> HorizontalAlignment {
        switch table.alignments.indices.contains(column) ? table.alignments[column] : .leading {
        case .leading: .leading
        case .center: .center
        case .trailing: .trailing
        }
    }

    private func textAlignment(_ column: Int) -> TextAlignment {
        switch table.alignments.indices.contains(column) ? table.alignments[column] : .leading {
        case .leading: .leading
        case .center: .center
        case .trailing: .trailing
        }
    }
}
