import SwiftUI

/// A Supervisor's state chip on the Coordinator dashboard (HUBV2), in the sessions board's chip look
/// (`MenuBarStateChip`): colours from `HubDashboardChipStyle`, drawn on its opaque base so a highlighted plate under it
/// never lowers its contrast.
struct HubDashboardChip: View {
    let state: HubSupervisorState
    @Environment(\.uiScale) private var scale
    @Environment(\.palette) private var palette
    @Environment(\.locale) private var locale

    var body: some View {
        let style = HubDashboardChipStyle(state)
        let shape = RoundedRectangle(cornerRadius: Layout.Radius.badge, style: .continuous)
        Text(verbatim: HubDashboardText.state(state, bundle: LocalizedBundle.bundle(for: locale), locale: locale))
            .uiFont(Typography.menuBarChip)
            .foregroundStyle(palette.asset(style.text))
            .lineLimit(1)
            .fixedSize()
            .padding(.horizontal, scale.length(Layout.menuBarChipPadding))
            .frame(height: scale.length(Layout.menuBarChipHeight))
            .background {
                shape.fill(palette.asset(style.base))
                shape.fill(palette.asset(style.fill))
            }
            .overlay {
                if style.isOutlined {
                    shape.strokeBorder(palette.separator, lineWidth: Layout.hairlineWidth)
                }
            }
    }
}
