import SwiftUI

/// The chip toast at the bottom of the Changes panel, over the end of the list and just above the commit area (git spec
/// §6, G04): 32 pt on `CardBackground`. The only place a commit's success shows. There is no Undo: the user decided
/// that Amend is the way to fix a commit.
struct CommitToastView: View {
    let success: CommitSuccess?
    @Environment(\.uiScale) private var scale
    @Environment(\.palette) private var palette

    var body: some View {
        ZStack {
            if let success {
                toast(success)
                    .transition(.opacity)
            }
        }
        .animation(Motion.commitToast(isShowing: success != nil), value: success)
    }

    private func toast(_ success: CommitSuccess) -> some View {
        HStack(spacing: scale.length(Layout.commitLineGap)) {
            Image(systemName: SymbolName.commitSuccess)
                .uiFont(Typography.commitSuccessGlyph)
                .foregroundStyle(palette.asset(.statusAddedText))
                .accessibilityHidden(true)
            CommitSuccessTextView(success: success)
                .foregroundStyle(palette.label)
        }
        .padding(.horizontal, scale.length(Layout.commitToastPadding))
        .frame(height: scale.length(Layout.commitToastHeight))
        .background {
            RoundedRectangle(cornerRadius: Layout.Radius.group, style: .continuous)
                .fill(palette.cardBackground)
                .shadow(color: palette.chipShadow, radius: Elevation.chip.layerRadius, y: Elevation.chip.offsetY)
        }
        .padding(.horizontal, scale.length(Layout.commitAreaHorizontalPadding))
        .padding(.bottom, scale.length(Layout.commitToastBottomInset))
        .accessibilityElement(children: .combine)
    }
}
