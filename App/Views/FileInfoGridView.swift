import SwiftUI

/// The Get Info group (Kite Sky): the item's real icon beside the name (22 pt semibold, tracked, at most
/// `Limits.detailTitleMaxLines` lines, then tail-truncated) and the path (SF Mono 11.5, secondary, wrapping; both
/// selectable); with details, the `InfoCardView` below. It takes the full width it is offered (`FileInfoBlockView`
/// caps it at `Layout.fileInfoMaxWidth`).
struct FileInfoGridView: View {
    let icon: FileIconSource
    let icons: FileIconStore
    let name: String
    let path: String
    var details: [(key: Text, value: Text)] = []
    @Environment(\.uiScale) private var scale
    @Environment(\.palette) private var palette

    var body: some View {
        VStack(alignment: .leading, spacing: scale.length(Layout.fileDetailCardGap)) {
            HStack(alignment: .center, spacing: scale.length(Layout.fileDetailIconTitleGap)) {
                FileIconView(source: icon, size: scale.length(Layout.fileDetailIconSize), store: icons)
                title
            }
            .padding(.horizontal, scale.length(Layout.cardRowHorizontalPadding))
            if !details.isEmpty {
                InfoCardView(rows: details)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var title: some View {
        VStack(alignment: .leading, spacing: scale.length(Layout.spacingXXSmall)) {
            Text(verbatim: name)
                .uiFont(Typography.detailTitle)
                .tracking(Typography.detailTitleTracking)
                .foregroundStyle(palette.label)
                .lineLimit(Limits.detailTitleMaxLines)
                .truncationMode(.tail)
                .fixedSize(horizontal: false, vertical: true)
                .help(Text(verbatim: name))
            Text(verbatim: path)
                .uiFont(Typography.monoPath)
                .foregroundStyle(palette.secondaryLabel)
                .fixedSize(horizontal: false, vertical: true)
                .help(Text(verbatim: path))
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .textSelection(.enabled)
    }
}
