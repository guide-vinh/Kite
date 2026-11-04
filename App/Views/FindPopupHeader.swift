import SwiftUI

/// The Find in Files popup's title row: "Find in Files" on the left; on the right the search's state — "Searching…",
/// "Showing first N results" (SunText, as in the sidebar) or "Matches: n · Files: m".
struct FindPopupHeader: View {
    let viewModel: FindInFilesViewModel
    @Environment(\.palette) private var palette

    var body: some View {
        HStack(spacing: Layout.spacingMedium) {
            Text("findPopup.title", tableName: "Search")
                .font(Typography.headline)
                .foregroundStyle(palette.label)
                .accessibilityAddTraits(.isHeader)
            Spacer(minLength: Layout.spacingMedium)
            status
                .font(Typography.callout)
                .lineLimit(1)
        }
        .padding(.horizontal, Layout.spacingXLarge)
        .frame(height: Layout.findPopupTitleRowHeight)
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
