import SwiftUI

/// The sidebar's Search segment (Find in Files, ⇧⌘F): the query field with its case / whole word / regex toggles, an
/// inline error for an invalid regular expression (SunText like "Folder not found": system red text is below 4.5:1 on
/// the sidebar), the optional include / exclude fields and the "Showing first N results" / "No results" line, then
/// the results grouped by file. ⇧⌘F focuses the query field
/// (`FindInFilesViewModel.focusRequest`); Return searches at once.
struct FindInFilesView: View {
    @Bindable var viewModel: FindInFilesViewModel
    let icons: FileIconStore
    @FocusState private var isQueryFocused: Bool
    @Environment(\.palette) private var palette

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            VStack(alignment: .leading, spacing: Layout.spacingMedium) {
                FindQueryBar(viewModel: viewModel, isQueryFocused: $isQueryFocused)
                if let error = viewModel.patternError {
                    Text(verbatim: error)
                        .font(Typography.callout)
                        .foregroundStyle(palette.sunText)
                        .fixedSize(horizontal: false, vertical: true)
                }
                FindFiltersView(viewModel: viewModel)
                status
            }
            .padding(.horizontal, Layout.spacingLarge)
            .padding(.bottom, Layout.spacingMedium)
            FindResultsList(viewModel: viewModel, icons: icons)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .task(id: viewModel.focusRequest) {
            if viewModel.focusRequest > 0 {
                isQueryFocused = true
            }
        }
    }

    @ViewBuilder private var status: some View {
        if viewModel.isTruncated {
            Text(verbatim: SearchText.truncatedNotice(limit: viewModel.resultLimit))
                .font(Typography.callout)
                .foregroundStyle(palette.sunText)
        } else if viewModel.isSearching {
            Text("find.searching", tableName: "Search")
                .font(Typography.callout)
                .foregroundStyle(palette.secondaryLabel)
        } else if viewModel.showsNoResults {
            Text("find.noResults", tableName: "Search")
                .font(Typography.callout)
                .foregroundStyle(palette.secondaryLabel)
        }
    }
}
