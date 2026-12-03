import SwiftUI

/// The Coordinator dashboard's place in a window too narrow for the panel (HUBV2, `HubDashboardPlacement`): a thin
/// column with one button that shows the panel over the terminal, with the number of decisions waiting under it.
struct HubDashboardStrip: View {
    let snapshot: HubDashboardSnapshot?
    let show: () -> Void
    @Environment(\.uiScale) private var scale
    @Environment(\.palette) private var palette
    @Environment(\.locale) private var locale

    var body: some View {
        let label = HubDashboardText.showOver(bundle: LocalizedBundle.bundle(for: locale), locale: locale)
        VStack(spacing: scale.length(Layout.hubDashboardItemSpacing)) {
            Button(action: show) {
                Image(systemName: SymbolName.hubDashboardPanel)
                    .accessibilityLabel(Text(verbatim: label))
            }
            .buttonStyle(.borderless)
            .foregroundStyle(palette.secondaryLabel)
            if let count = snapshot?.decisionRows.count, count > 0 {
                Text(verbatim: count.formatted(.number.locale(locale)))
                    .uiFont(Typography.menuBarChip)
                    .foregroundStyle(palette.sunText)
            }
            Spacer(minLength: 0)
        }
        .padding(.top, scale.length(Layout.hubDashboardPadding))
        .frame(width: scale.length(Layout.hubDashboardStripWidth))
    }
}
