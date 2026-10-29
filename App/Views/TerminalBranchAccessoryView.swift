import SwiftUI

/// The terminal strip's trailing branch item ("⑂ main" in AccentText, then the sun "↑2 ↓1" chip), one line. The HEAD
/// text truncates in the middle; the chip never shrinks. The full text is the tooltip and the accessibility label.
struct TerminalBranchAccessoryView: View {
    let accessory: BranchAccessory

    var body: some View {
        HStack(spacing: Layout.branchAccessoryGap) {
            Image(systemName: SymbolName.branch)
                .foregroundStyle(Palette.accentText)
            Text(verbatim: accessory.head)
                .font(Typography.branchAccessory)
                .foregroundStyle(Palette.accentText)
                .lineLimit(1)
                .truncationMode(.middle)
            if let counts = accessory.counts {
                AheadBehindChipView(text: counts)
            }
        }
        .font(Typography.branchAccessory)
        .padding(.horizontal, Layout.branchAccessoryHorizontalPadding)
        .frame(height: Layout.terminalTabBarHeight)
        .overlay(alignment: .leading) {
            Palette.separator.frame(width: Layout.hairlineWidth)
        }
        .overlay(alignment: .bottom) {
            Palette.separator.frame(height: Layout.hairlineWidth)
        }
        .help(accessory.accessibilityLabel)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessory.accessibilityLabel)
    }
}
