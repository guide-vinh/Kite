import SwiftUI

/// The terminal strip's trailing branch item ("⑂ main" in AccentText, then the sun "↑2 ↓1" chip), one line. The HEAD
/// text truncates in the middle; the chip never shrinks. No leading separator: as the Kite Sky design, the strip's
/// only vertical separator is the one before "+". The full text is the tooltip and the accessibility label.
struct TerminalBranchAccessoryView: View {
    let accessory: BranchAccessory
    @Environment(\.palette) private var palette

    var body: some View {
        HStack(spacing: Layout.branchAccessoryGap) {
            Image(systemName: SymbolName.branch)
                .foregroundStyle(palette.accentText)
            Text(verbatim: accessory.head)
                .font(Typography.branchAccessory)
                .foregroundStyle(palette.accentText)
                .lineLimit(1)
                .truncationMode(.middle)
            if let counts = accessory.counts {
                AheadBehindChipView(text: counts)
            }
        }
        .font(Typography.branchAccessory)
        .padding(.horizontal, Layout.branchAccessoryHorizontalPadding)
        .frame(height: Layout.terminalTabBarHeight)
        .overlay(alignment: .bottom) {
            palette.separator.frame(height: Layout.hairlineWidth)
        }
        .help(accessory.accessibilityLabel)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessory.accessibilityLabel)
    }
}
