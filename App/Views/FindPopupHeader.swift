import SwiftUI

/// The Find in Files popup's filter line (Floating Glass spec §2 "Popups"), under the query row: the
/// `line.3.horizontal.decrease` glyph, the include / exclude globs behind their disclosure (`FindFiltersView`), and on
/// the right the search's state — "Searching…", "Showing first N results" (SunText, as in the sidebar) or
/// "Matches: n · Files: m". The card's "Find in Files" title is its accessibility label.
struct FindPopupHeader: View {
    let viewModel: FindInFilesViewModel
    @Environment(\.uiScale) private var scale
    @Environment(\.palette) private var palette

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: scale.length(Layout.spacingMedium)) {
                Image(systemName: SymbolName.findFilterLine)
                    .uiFont(Typography.callout)
                    .foregroundStyle(palette.secondaryLabel)
                    .accessibilityHidden(true)
                FindFiltersView(viewModel: viewModel, fieldsInRow: true)
                Spacer(minLength: scale.length(Layout.spacingMedium))
                status
                    .uiFont(Typography.callout)
                    .lineLimit(1)
            }
            .padding(.horizontal, scale.length(Layout.spacingXLarge))
            .frame(minHeight: scale.length(Layout.findPopupTitleRowHeight))
            Rectangle()
                .fill(palette.separator)
                .frame(height: Layout.hairlineWidth)
        }
    }

    @ViewBuilder private var status: some View {
        if viewModel.isSearching {
            Text("find.searching", tableName: "Search")
                .foregroundStyle(palette.secondaryLabel)
        } else if viewModel.isTruncated {
            Text(verbatim: SearchText.truncatedNotice(limit: viewModel.resultLimit))
                .foregroundStyle(palette.sunText)
        } else if !viewModel.groups.isEmpty {
            Text(verbatim: SearchText.popupSummary(matches: viewModel.matchCount, files: viewModel.groups.count))
                .foregroundStyle(palette.secondaryLabel)
        }
    }
}
