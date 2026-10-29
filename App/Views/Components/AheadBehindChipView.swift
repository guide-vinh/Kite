import SwiftUI

/// The sun-amber "↑2 ↓1" chip (SunText on a SunFill capsule, monospaced digits). It never shrinks. Used by the Changes
/// header and the terminal strip's branch accessory.
struct AheadBehindChipView: View {
    let text: String

    var body: some View {
        Text(verbatim: text)
            .font(Typography.chip)
            .monospacedDigit()
            .foregroundStyle(Palette.sunText)
            .lineLimit(1)
            .fixedSize()
            .padding(.horizontal, Layout.chipHorizontalPadding)
            .padding(.vertical, Layout.chipVerticalPadding)
            .background(Palette.sunFill, in: Capsule())
    }
}
