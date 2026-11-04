import SwiftUI

/// Search Everywhere's card (double-⇧, Go to File, Find Action): Quick Open's card (`QuickOpenCard`: scrim, look,
/// position) with the query field, the tab bar (All / Files / Actions / Settings) and the rows of the tab — in All
/// grouped by kind under headers, then the "Find in Files: <query>" row — or a status line (with that row under it in
/// All). Colours come from the theme's palette.
struct SearchEverywhereOverlay: View {
    let viewModel: SearchEverywhereViewModel
    let icons: FileIconStore
    @Environment(\.palette) private var palette
    @Environment(\.openSettings) private var openSettings

    var body: some View {
        QuickOpenCard(accessibilityLabel: accessibilityLabel, dismiss: viewModel.dismiss) {
            field
            Divider()
            SearchEverywhereTabBar(selection: viewModel.tab, select: viewModel.select)
            let status = viewModel.statusText
            if let status {
                Divider()
                Text(status)
                    .font(Typography.callout)
                    .foregroundStyle(palette.secondaryLabel)
                    .frame(maxWidth: .infinity, minHeight: Layout.quickOpenMessageHeight)
            }
            // The rows; under a status line ("No matches") only All's "Find in Files: …" row.
            if status == nil || viewModel.textSearchItem != nil {
                Divider()
                SearchEverywhereResults(viewModel: viewModel, icons: icons)
            }
        }
        .onAppear {
            let openSettings = openSettings
            viewModel.openSettingsWindow = { openSettings() }
        }
    }

    private var accessibilityLabel: String {
        String(localized: "searchEverywhere.accessibility.field", table: "Search")
    }

    private var field: some View {
        HStack(spacing: Layout.spacingMedium) {
            Image(systemName: SymbolName.search)
                .font(Typography.body)
                .foregroundStyle(palette.secondaryLabel)
                .accessibilityHidden(true)
            QuickOpenField(
                viewModel: viewModel,
                placeholder: String(localized: "searchEverywhere.placeholder", table: "Search"),
                accessibilityLabel: accessibilityLabel,
                installFocusRestorer: { restore in
                    viewModel.restoreFocus = restore
                }
            )
        }
        .padding(.horizontal, Layout.spacingXLarge)
        .frame(height: Layout.quickOpenFieldHeight)
    }
}
