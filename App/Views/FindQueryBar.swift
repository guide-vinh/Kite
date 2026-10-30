import SwiftUI

/// Find in Files' query field and its three option toggles (Match Case, Match Whole Word, Use Regular Expression):
/// SF Symbol toggle buttons with a tooltip and a VoiceOver label each. Return in the field searches at once.
struct FindQueryBar: View {
    @Bindable var viewModel: FindInFilesViewModel
    var isQueryFocused: FocusState<Bool>.Binding

    var body: some View {
        HStack(spacing: Layout.spacingXSmall) {
            TextField(
                String(localized: "find.placeholder", table: "Search"),
                text: $viewModel.query
            )
            .textFieldStyle(.roundedBorder)
            .focused(isQueryFocused)
            .onSubmit {
                viewModel.searchNow()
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
                title: String(localized: "find.option.regex", table: "Search")
            )
        }
    }

    private func option(_ isOn: Binding<Bool>, symbol: String, title: String) -> some View {
        FindOptionToggle(isOn: isOn, symbol: symbol, title: title)
    }
}
