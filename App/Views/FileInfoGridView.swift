import SwiftUI

/// The Get Info grid: the item's real icon beside the name (title, semibold, the title column's full width, at most
/// `Limits.detailTitleMaxLines` lines, then tail-truncated) and the path (SF Mono, secondary, wrapping; both
/// selectable); with details, a hairline and a key/value grid whose values align with the name. It takes the full
/// width it is offered (`FileInfoBlockView` caps it at `Layout.fileInfoMaxWidth`).
struct FileInfoGridView: View {
    let icon: FileIconSource
    let icons: FileIconStore
    let name: String
    let path: String
    var details: [(key: Text, value: Text)] = []

    var body: some View {
        Grid(alignment: .leading, horizontalSpacing: Layout.spacingXLarge, verticalSpacing: Layout.spacingMedium) {
            GridRow(alignment: .center) {
                FileIconView(source: icon, size: Layout.fileDetailIconSize, store: icons)
                    .gridColumnAlignment(.trailing)
                title
            }
            if !details.isEmpty {
                GridRow {
                    // A zero-size spacer cell, not `Color.clear.gridCellUnsizedAxes(...)`: that flexible cell made
                    // `Grid` split the offered width evenly between both columns, so the title column got about
                    // half of it.
                    Palette.clear
                        .frame(width: .zero, height: .zero)
                    Palette.separator
                        .frame(height: Layout.hairlineWidth)
                        .padding(.vertical, Layout.spacingLarge)
                }
                ForEach(details.indices, id: \.self) { index in
                    InfoRowView(key: details[index].key, value: details[index].value)
                }
            }
        }
    }

    private var title: some View {
        VStack(alignment: .leading, spacing: Layout.spacingXXSmall) {
            Text(verbatim: name)
                .font(Typography.detailTitle)
                .foregroundStyle(Palette.label)
                .lineLimit(Limits.detailTitleMaxLines)
                .truncationMode(.tail)
                .fixedSize(horizontal: false, vertical: true)
                .help(Text(verbatim: name))
            Text(verbatim: path)
                .font(Typography.monoSmall)
                .foregroundStyle(Palette.secondaryLabel)
                .fixedSize(horizontal: false, vertical: true)
                .help(Text(verbatim: path))
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .textSelection(.enabled)
    }
}
