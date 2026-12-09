import SwiftUI

/// A count in an `AccentSoft` pill (16 pt high, at least as wide; `AccentText` 10.5 semibold, monospaced digits), as
/// after the navigator's Changes label. It never shrinks.
struct CountBadgeView: View {
    let text: String
    /// Tighter side padding, for a row that would otherwise be cut (`SidebarNavigatorView`).
    var isCompact = false
    @Environment(\.uiScale) private var scale
    @Environment(\.palette) private var palette

    var body: some View {
        Text(verbatim: text)
            .uiFont(Typography.countBadge)
            .monospacedDigit()
            .foregroundStyle(palette.accentText)
            .lineLimit(1)
            .fixedSize()
            .padding(.horizontal, scale.length(
                isCompact ? Layout.countBadgeCompactPadding : Layout.countBadgeHorizontalPadding
            ))
            .frame(minWidth: scale.length(Layout.countBadgeHeight), minHeight: scale.length(Layout.countBadgeHeight))
            .background(palette.accentSoft, in: RoundedRectangle(cornerRadius: Layout.Radius.badge))
    }
}
