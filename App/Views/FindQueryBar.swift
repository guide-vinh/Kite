import SwiftUI

/// Find in Files' query field and its three option toggles (Match Case, Match Whole Word, Use Regular Expression):
/// SF Symbol toggle buttons with a tooltip and a VoiceOver label each (the regex tooltip adds that case-insensitive
/// regex is ASCII-only inside a repository). Return in the field searches at once.
///
/// In the popup the field also takes its keys (`keys`): ↑/↓ move the selection over the results, Return opens the
/// selected line (⌘↩ / ⇧↩ keep the popup open), Esc closes. Without `keys` (the sidebar) they do what they did.
struct FindQueryBar: View {
    @Bindable var viewModel: FindInFilesViewModel
    var isQueryFocused: FocusState<Bool>.Binding
    var keys: FindPopupKeys?
    @Environment(\.uiScale) private var scale

    var body: some View {
        HStack(spacing: scale.length(Layout.spacingXSmall)) {
            TextField(
                String(localized: "find.placeholder", table: "Search"),
                text: $viewModel.query
            )
            .findQueryFieldStyle(inPopup: keys != nil)
            .focused(isQueryFocused)
            .onSubmit {
                viewModel.searchNow()
            }
            .onKeyPress(keys: FindPopupKeys.handledKeys, phases: .down) { press in
                keys?.handle(press) ?? .ignored
            }
            .accessibilityLabel(Text("find.field.label", tableName: "Search"))
            option(
                $viewModel.isCaseSensitive, symbol: SymbolName.matchCase,
                title: String(localized: "find.option.matchCase", table: "Search")
            )
            option(
                $viewModel.isWholeWord, symbol: SymbolName.wholeWord,
                title: String(localized: "find.option.wholeWord", table: "Search")
            )
            option(
                $viewModel.isRegex, symbol: SymbolName.regularExpression,
                title: String(localized: "find.option.regex", table: "Search"), help: SearchText.regexOptionHelp()
            )
        }
    }

    private func option(_ isOn: Binding<Bool>, symbol: String, title: String, help: String? = nil) -> some View {
        FindOptionToggle(isOn: isOn, symbol: symbol, title: title, help: help)
    }
}
