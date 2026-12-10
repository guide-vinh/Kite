import SwiftUI

/// The footer of a popup card (Floating Glass spec §2 "Popups"): 34 pt on `CardBackground` under a hairline, the key
/// cap hints in one row ("↑↓ Navigate   ↩ Open"; esc is the field row's cap), each a `KeyCapView` and an 11.5 pt
/// secondary label.
/// Decorative for VoiceOver: the field's keys are announced with the field.
struct PopupFooterView: View {
    let hints: [PopupFooterHint]
    @Environment(\.uiScale) private var scale
    @Environment(\.palette) private var palette

    var body: some View {
        VStack(spacing: 0) {
            Rectangle()
                .fill(palette.separator)
                .frame(height: Layout.hairlineWidth)
            HStack(spacing: scale.length(Layout.popupFooterHintGap)) {
                ForEach(hints) { hint in
                    HStack(spacing: scale.length(Layout.emptyStateHintGap)) {
                        KeyCapView(text: hint.keyCapText())
                        hint.title
                            .uiFont(Typography.keyCapHint)
                            .foregroundStyle(palette.secondaryLabel)
                            .lineLimit(1)
                            .fixedSize()
                    }
                }
                Spacer(minLength: 0)
            }
            .padding(.horizontal, scale.length(Layout.spacingXLarge))
            .frame(height: scale.length(Layout.popupFooterHeight))
        }
        .background(palette.cardBackground)
        .accessibilityHidden(true)
    }
}
