import SwiftUI

/// A count in an `AccentSoft` pill (16 pt high, at least as wide; `AccentText` 10.5 semibold, monospaced digits), as
/// after the navigator's Changes label. It never shrinks.
struct CountBadgeView: View {
    let text: String
    @Environment(\.palette) private var palette

    var body: some View {
        Text(verbatim: text)
            .font(Typography.countBadge)
            .monospacedDigit()
            .foregroundStyle(palette.accentText)
            .lineLimit(1)
            .fixedSize()
            .padding(.horizontal, Layout.countBadgeHorizontalPadding)
            .frame(minWidth: Layout.countBadgeHeight, minHeight: Layout.countBadgeHeight)
            .background(palette.accentSoft, in: RoundedRectangle(cornerRadius: Layout.Radius.badge))
    }
}
