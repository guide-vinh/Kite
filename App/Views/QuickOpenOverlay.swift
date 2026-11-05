import SwiftUI

/// Quick Open's card at the top centre of the project window (Xcode's Open Quickly), also used for Recent Files: the
/// query field, then the results (at most `Layout.quickOpenVisibleRows` visible, the list scrolls to the selection), or
/// the index error / "Indexing…" / "No matches" / "No open files". The scrim and the card's look are `QuickOpenCard`.
/// Colours come from the theme's palette.
struct QuickOpenOverlay: View {
    let viewModel: QuickOpenViewModel
    let icons: FileIconStore
    @Environment(\.palette) private var palette

    var body: some View {
        QuickOpenCard(accessibilityLabel: accessibilityLabel, dismiss: viewModel.dismiss) {
            field
            if let message {
                Divider()
                Text(message)
                    .font(Typography.callout)
                    .foregroundStyle(palette.secondaryLabel)
                    .frame(maxWidth: .infinity, minHeight: Layout.quickOpenMessageHeight)
            } else if !viewModel.rows.isEmpty {
                Divider()
                results
            }
        }
    }

    private var isRecentFiles: Bool {
        viewModel.mode == .recentFiles
    }

    private var accessibilityLabel: String {
        isRecentFiles
            ? String(localized: "recentFiles.accessibility.field", table: "Search")
            : String(localized: "quickOpen.accessibility.field", table: "Search")
    }

    private var field: some View {
        HStack(spacing: Layout.spacingMedium) {
            Image(systemName: isRecentFiles ? SymbolName.recentFiles : SymbolName.search)
                .font(Typography.body)
                .foregroundStyle(palette.secondaryLabel)
                .accessibilityHidden(true)
            QuickOpenField(
                viewModel: viewModel,
                placeholder: isRecentFiles
                    ? String(localized: "recentFiles.placeholder", table: "Search")
                    : String(localized: "quickOpen.placeholder", table: "Search"),
                accessibilityLabel: accessibilityLabel
            )
        }
        .padding(.horizontal, Layout.spacingXLarge)
        .frame(height: Layout.quickOpenFieldHeight)
    }

    private var results: some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(spacing: 0) {
                    ForEach(Array(viewModel.rows.enumerated()), id: \.element.id) { index, row in
                        QuickOpenRowView(row: row, isSelected: index == viewModel.selectedIndex, icons: icons)
                            .id(row.id)
                            .onTapGesture {
                                viewModel.confirm(row)
                            }
                    }
                }
                .padding(.vertical, Layout.spacingXSmall)
            }
            .frame(maxHeight: Layout.quickOpenRowHeight * Layout.quickOpenVisibleRows)
            .fixedSize(horizontal: false, vertical: true)
            .onChange(of: viewModel.selectedIndex) { _, index in
                if viewModel.rows.indices.contains(index) {
                    proxy.scrollTo(viewModel.rows[index].id)
                }
            }
        }
    }

    /// The index error when it could not be built; "Indexing…" until it is built; "No matches" for a query that found
    /// nothing; "No open files" for Recent Files without tabs.
    private var message: String? {
        if !viewModel.isQueryEmpty, let failure = viewModel.indexFailure {
            return SearchText.quickOpenIndexFailed(reason: failure.localizedDescription)
        }
        if !viewModel.isQueryEmpty, viewModel.isIndexing {
            return String(localized: "quickOpen.indexing", table: "Search")
        }
        if viewModel.showsNoMatches {
            return String(localized: "quickOpen.noMatches", table: "Search")
        }
        if viewModel.showsNoRecentFiles {
            return String(localized: "recentFiles.empty", table: "Search")
        }
        return nil
    }
}
