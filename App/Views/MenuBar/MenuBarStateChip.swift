import SwiftUI

/// A menu bar row's state chip (step 52): "Working", "Needs you", "Idle" or "Error" in `MenuBarChipStyle`'s colours.
/// Never truncates; hidden from VoiceOver (the row's label says the state).
struct MenuBarStateChip: View {
    let state: MenuBarSessionState
    @Environment(\.uiScale) private var scale
    @Environment(\.palette) private var palette
    @Environment(\.locale) private var locale

    var body: some View {
        let style = MenuBarChipStyle(state)
        Text(verbatim: MenuBarRowText.chip(state, bundle: LocalizedBundle.bundle(for: locale), locale: locale))
            .uiFont(Typography.menuBarChip)
            .foregroundStyle(palette.asset(style.text))
            .lineLimit(1)
            .fixedSize()
            .padding(.horizontal, scale.length(Layout.menuBarChipPadding))
            .frame(height: scale.length(Layout.menuBarChipHeight))
            .background(
                palette.asset(style.fill),
                in: RoundedRectangle(cornerRadius: Layout.Radius.badge, style: .continuous)
            )
            .accessibilityHidden(true)
    }
}
