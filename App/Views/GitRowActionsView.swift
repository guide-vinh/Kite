import SwiftUI

/// A Changes row's trailing actions while the pointer is over it (git spec §4): the row's `actions`, each a 20 pt
/// button with its tooltip. They act on this row only, never on a selection.
struct GitRowActionsView: View {
    let row: GitChangeRow
    let perform: (GitChangeRowAction) -> Void
    @Environment(\.uiScale) private var scale
    @Environment(\.changesRowPressedOverride) private var pressedOverride
    @Environment(\.locale) private var locale

    var body: some View {
        HStack(spacing: scale.length(Layout.changeActionGap)) {
            ForEach(row.actions) { action in
                Button {
                    perform(action)
                } label: {
                    Image(systemName: action.symbol)
                }
                .buttonStyle(GitRowActionButtonStyle(action: action, isForcedPressed: pressedOverride == action))
                .help(Text(verbatim: action.title(locale: locale)))
                .accessibilityLabel(Text(verbatim: action.title(locale: locale)))
            }
        }
    }
}
