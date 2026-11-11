import SwiftUI

/// Find in Files' query field and its three option toggles (Match Case, Match Whole Word, Use Regular Expression):
/// SF Symbol toggle buttons with a tooltip and a VoiceOver label each (the regex tooltip adds that case-insensitive
/// regex is ASCII-only inside a repository). Return in the field searches at once.
///
/// The field takes its keys (`keys`): ↑/↓ move the selection over the results, Return opens the selected line (⌘↩ / ⇧↩
/// keep the popup open), Esc closes, and the keyboard when `focusRequest` changes.
struct FindQueryBar: View {
    @Bindable var viewModel: FindInFilesViewModel
    let focusRequest: Int
    let keys: FindPopupKeys
    @Environment(\.uiScale) private var scale
    @Environment(\.locale) private var locale

    var body: some View {
        HStack(spacing: scale.length(Layout.spacingXSmall)) {
            FindPopupTextField(
                text: viewModel.query,
                placeholder: String(localized: "find.placeholder", table: "Search", bundle: bundle, locale: locale),
                accessibilityLabel: String(
                    localized: "find.field.label",
                    table: "Search",
                    bundle: bundle,
                    locale: locale
                ),
                font: Typography.popupField,
                textHeight: Layout.findPopupQueryTextHeight,
                keys: keys,
                focusRequest: focusRequest,
                onSubmit: { viewModel.searchNow() }
            ) { text in
                viewModel.query = text
            }
            option(
                $viewModel.isCaseSensitive, symbol: SymbolName.matchCase,
                title: String(localized: "find.option.matchCase", table: "Search", bundle: bundle, locale: locale)
            )
            option(
                $viewModel.isWholeWord, symbol: SymbolName.wholeWord,
                title: String(localized: "find.option.wholeWord", table: "Search", bundle: bundle, locale: locale)
            )
            option(
                $viewModel.isRegex, symbol: SymbolName.regularExpression,
                title: String(localized: "find.option.regex", table: "Search", bundle: bundle, locale: locale),
                help: SearchText.regexOptionHelp(
                    bundle: bundle,
                    locale: locale
                )
            )
        }
    }

    /// The string tables of the view's language (`\.locale`), so strings built in code follow it (renders, previews).
    private var bundle: Bundle {
        LocalizedBundle.bundle(for: locale)
    }

    private func option(_ isOn: Binding<Bool>, symbol: String, title: String, help: String? = nil) -> some View {
        FindOptionToggle(isOn: isOn, symbol: symbol, title: title, help: help)
    }
}
