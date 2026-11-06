import SwiftUI

/// Quick Open's card at the top centre of the project window (Xcode's Open Quickly), also used for Recent Files: the
/// query field, then the results (at most `Layout.quickOpenVisibleRows` visible, the list scrolls to the selection), or
/// the index error / "Indexing…" / "No matches" / "No open files". The scrim and the card's look are `QuickOpenCard`.
/// Colours come from the theme's palette.
struct QuickOpenOverlay: View {
    let viewModel: QuickOpenViewModel
    let icons: FileIconStore
    @Environment(\.uiScale) private var scale
    @Environment(\.palette) private var palette

    var body: some View {
        QuickOpenCard(
            accessibilityLabel: accessibilityLabel, footer: PopupFooterHint.listFooter, dismiss: viewModel.dismiss
        ) {
            field
            if let message {
                Text(message)
                    .uiFont(Typography.callout)
                    .foregroundStyle(palette.secondaryLabel)
                    .frame(maxWidth: .infinity, minHeight: scale.length(Layout.quickOpenMessageHeight))
            } else if !viewModel.rows.isEmpty {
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
        PopupFieldRow(symbol: isRecentFiles ? SymbolName.recentFiles : SymbolName.search) {
            QuickOpenField(
                viewModel: viewModel,
                placeholder: isRecentFiles
                    ? String(localized: "recentFiles.placeholder", table: "Search")
                    : String(localized: "quickOpen.placeholder", table: "Search"),
                accessibilityLabel: accessibilityLabel
            )
        }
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
                .padding(.vertical, scale.length(Layout.popupRowInset))
                .background(PopupScrollOriginSnap())
            }
            .frame(maxHeight: listMaxHeight)
            .fixedSize(horizontal: false, vertical: true)
            .popupSelectionScroll(following: viewModel.selectedIndex) { index in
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

    /// `Layout.quickOpenVisibleRows` rows plus the list's inset above and below.
    private var listMaxHeight: CGFloat {
        scale.length(Layout.quickOpenRowHeight) * Layout.quickOpenVisibleRows + 2 * scale.length(Layout.popupRowInset)
    }
}
