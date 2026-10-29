import SwiftUI

/// The terminal strip's trailing branch item ("⑂ main ↑2 ↓1"): caption, secondary, one line. The HEAD text truncates
/// in the middle; the counts never shrink. The full text is the tooltip and the accessibility label.
struct TerminalBranchAccessoryView: View {
    let accessory: BranchAccessory

    var body: some View {
        HStack(spacing: Layout.branchAccessoryGap) {
            Image(systemName: SymbolName.branch)
            Text(verbatim: accessory.head)
                .lineLimit(1)
                .truncationMode(.middle)
            if let counts = accessory.counts {
                Text(verbatim: counts)
                    .monospacedDigit()
                    .lineLimit(1)
                    .fixedSize()
            }
        }
        .font(Typography.branchAccessory)
        .foregroundStyle(Palette.secondaryLabel)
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
