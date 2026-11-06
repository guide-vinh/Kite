import SwiftUI

/// Quick Open's card at the top centre of the project window (Xcode's Open Quickly), also used for Recent Files: the
/// query field, then the results (`QuickOpenResults`: at most `Layout.quickOpenVisibleRows` visible, or what the window
/// leaves room for; the list scrolls to the selection), or the index error / "Indexing…" / "No matches" / "No open
/// files". The scrim and the card's look are `QuickOpenCard`. Colours come from the theme's palette.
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
                QuickOpenResults(viewModel: viewModel, icons: icons)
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
                accessibilityLabel: accessibilityLabel,
                installFocusRestorer: { restore in
                    viewModel.restoreFocus = restore
                }
            )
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
