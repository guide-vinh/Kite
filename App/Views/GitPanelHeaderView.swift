import CoreKit
import SwiftUI

/// The Changes tab's repository header: a 24 pt branch row (glyph, branch in AccentText / "Detached at <hash>" /
/// "<branch> — No commits yet", trailing sun "↑2 ↓1" chip) and, during a merge or rebase, an inset sun banner.
struct GitPanelHeaderView: View {
    let presentation: GitStatusPresentation
    @Environment(\.uiScale) private var scale
    @Environment(\.palette) private var palette

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            branchRow
            if let notice = presentation.operationNotice, let symbol = operationSymbol {
                BannerView(style: .gitOperation(systemImage: symbol, palette: palette), message: Text(verbatim: notice))
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var branchRow: some View {
        HStack(spacing: scale.length(Layout.rowInnerSpacing)) {
            Image(systemName: headSymbol)
                .foregroundStyle(headColor)
                .frame(width: scale.length(Layout.mediumIconSize))
                .accessibilityHidden(true)
            Text(GitHeadStyledTitle.text(for: presentation.head, hashFont: scale.font(Typography.mono)))
                .uiFont(headFont)
                .foregroundStyle(headColor)
                .lineLimit(1)
                .truncationMode(.middle)
                .textSelection(.enabled)
            Spacer(minLength: scale.length(Layout.spacingMedium))
            if let aheadBehind = presentation.aheadBehindText {
                AheadBehindChipView(text: aheadBehind)
            }
        }
        .padding(.horizontal, scale.length(Layout.spacingXLarge))
        .frame(minHeight: scale.length(Layout.branchRowHeight))
    }

    /// The branch name is a headline; the detached and unborn sentences read as body text.
    private var headFont: FontToken {
        if case .branch = presentation.head {
            return Typography.headline
        }
        return Typography.body
    }

    /// A branch reads in the accent; the detached and unborn sentences stay primary text.
    private var headColor: Color {
        if case .branch = presentation.head {
            return palette.accentText
        }
        return palette.label
    }

    private var headSymbol: String {
        if case .detached = presentation.head {
            return SymbolName.detachedHead
        }
        return SymbolName.branch
    }

    private var operationSymbol: String? {
        switch presentation.operation {
        case .none: nil
        case .merging: SymbolName.merging
        case .rebasing: SymbolName.rebasing
        }
    }
}
