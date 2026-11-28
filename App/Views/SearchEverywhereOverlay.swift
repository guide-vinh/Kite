import SwiftUI

/// Search Everywhere's card (double-⇧, Go to File, Find Action): Quick Open's card (`QuickOpenCard`: scrim, look,
/// position) with the query field, the tab bar (All / Files / Actions / Settings) and the rows of the tab — in All
/// grouped by kind under headers, then the "Find in Files: <query>" row — or a status line (with that row under it in
/// All). Colours come from the theme's palette.
struct SearchEverywhereOverlay: View {
    let viewModel: SearchEverywhereViewModel
    let icons: FileIconStore
    @Environment(\.uiScale) private var scale
    @Environment(\.palette) private var palette
    @Environment(\.openSettings) private var openSettings
    @Environment(\.locale) private var locale

    var body: some View {
        QuickOpenCard(
            accessibilityLabel: accessibilityLabel, footer: PopupFooterHint.listFooter, dismiss: viewModel.dismiss
        ) {
            field
            SearchEverywhereTabBar(selection: viewModel.tab, select: viewModel.select)
            let status = viewModel.statusText(bundle: bundle, locale: locale)
            if let status {
                Divider()
                Text(status)
                    .uiFont(Typography.callout)
                    .foregroundStyle(palette.secondaryLabel)
                    .frame(maxWidth: .infinity, minHeight: scale.length(Layout.quickOpenMessageHeight))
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

    /// The string tables of the view's language (`\.locale`), so strings built in code follow it (renders, previews).
    private var bundle: Bundle {
        LocalizedBundle.bundle(for: locale)
    }

    private var accessibilityLabel: String {
        String(localized: "searchEverywhere.accessibility.field", table: "Search", bundle: bundle, locale: locale)
    }

    private var field: some View {
        PopupFieldRow(symbol: SymbolName.search) {
            QuickOpenField(
                viewModel: viewModel,
                placeholder: String(
                    localized: "searchEverywhere.placeholder",
                    table: "Search",
                    bundle: bundle,
                    locale: locale
                ),
                accessibilityLabel: accessibilityLabel,
                installFocusRestorer: { restore in
                    viewModel.restoreFocus = restore
                }
            )
        }
    }
}
