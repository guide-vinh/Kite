import SwiftUI

/// Git refused the switch (git spec §3): the error strip with the sentence and the conflicting files, the explanation,
/// Cancel and "Stash and switch…", which only asks (`BranchStashConfirmCard`). A create never gets here.
struct BranchRefusedCard: View {
    let target: BranchSwitchTarget
    let rows: [BranchConflictRow]
    let scroll: BranchCardScroll
    let cancel: () -> Void
    let stash: () -> Void
    @Environment(\.uiScale) private var scale
    @Environment(\.palette) private var palette
    @Environment(\.locale) private var locale

    var body: some View {
        BranchCardHeader(
            symbol: SymbolName.branchProblem,
            tint: palette.asset(.statusDeletedText),
            title: BranchPopupText.refusedTitle(target.name, bundle: bundle, locale: locale)
        )
        strip
        Text("git.switch.refused.hint", tableName: "Git")
            .uiFont(Typography.branchCardHint)
            .foregroundStyle(palette.secondaryLabel)
            .fixedSize(horizontal: false, vertical: true)
        BranchCardButtons(cancel: cancel) {
            Button(action: stash) {
                Text("git.switch.stash.action", tableName: "Git")
            }
            .buttonStyle(PrimaryButtonStyle())
        }
    }

    private var strip: some View {
        VStack(alignment: .leading, spacing: scale.length(Layout.spacingXSmall)) {
            Text(verbatim: BranchPopupText.refusedMessage(rows.count, bundle: bundle, locale: locale))
                .uiFont(Typography.branchCardBody)
                .foregroundStyle(palette.label)
                .fixedSize(horizontal: false, vertical: true)
            PopupCardScroller(maxHeight: listMaxHeight, onHeightChange: scroll.onHeightChange) {
                LazyVStack(spacing: 0) {
                    ForEach(rows) { BranchConflictRowView(row: $0) }
                }
            }
        }
        .padding(scale.length(Layout.branchStripPadding))
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            palette.errorBannerBackground,
            in: RoundedRectangle(cornerRadius: Layout.Radius.group, style: .continuous)
        )
    }

    private var listMaxHeight: CGFloat {
        let visibleRows = CGFloat(min(rows.count, Limits.switchConflictRows))
        return min(scale.length(Layout.branchConflictRowHeight) * visibleRows, scroll.maxHeight)
    }

    /// The `.lproj` of the view's `\.locale`: the sentences follow it, not the process's language.
    private var bundle: Bundle {
        LocalizedBundle.bundle(for: locale)
    }
}
