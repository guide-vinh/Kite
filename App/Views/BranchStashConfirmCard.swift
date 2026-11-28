import SwiftUI

/// The stash confirmation (git spec §3): what is stashed and that nothing is lost. Cancel (esc) goes back to the
/// refused card; "Stash and switch" (↩) is the only way to `stashAndSwitch`.
struct BranchStashConfirmCard: View {
    let target: BranchSwitchTarget
    let changes: Int
    let scroll: BranchCardScroll
    let cancel: () -> Void
    let confirm: () -> Void
    @Environment(\.uiScale) private var scale
    @Environment(\.palette) private var palette
    @Environment(\.locale) private var locale

    var body: some View {
        BranchCardHeader(
            symbol: SymbolName.branchStash,
            tint: palette.asset(.accentColor),
            title: BranchPopupText.stashTitle(
                changes, name: target.name, bundle: bundle, locale: locale
            )
        )
        PopupCardScroller(maxHeight: scroll.maxHeight, onHeightChange: scroll.onHeightChange) {
            Text(verbatim: BranchPopupText.stashMessage(target.name, bundle: bundle, locale: locale))
                .uiFont(Typography.branchCardBody)
                .foregroundStyle(palette.secondaryLabel)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        BranchCardButtons(cancel: cancel) {
            Button(action: confirm) {
                HStack(spacing: scale.length(Layout.branchCardKeyCapGap)) {
                    Text("git.switch.stash.confirm.action", tableName: "Git")
                    Text(verbatim: Shortcut(key: KeyEquivalent.return.character, modifiers: []).displayText())
                        .uiFont(Typography.keyCapHint)
                }
            }
            .buttonStyle(PrimaryButtonStyle())
        }
    }

    /// The `.lproj` of the view's `\.locale`: the sentences follow it, not the process's language.
    private var bundle: Bundle {
        LocalizedBundle.bundle(for: locale)
    }
}
