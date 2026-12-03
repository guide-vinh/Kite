import SwiftUI

/// A row's or a decision card's action buttons (HUBV2), in the sessions board's Review look; on one line when it fits,
/// else one under another, so no title is cut at a narrow width.
struct HubDashboardActionsLine: View {
    let row: HubSupervisorRow
    let actions: [HubDashboardAction]
    let dashboard: HubDashboardViewModel
    @Environment(\.uiScale) private var scale
    @Environment(\.locale) private var locale

    var body: some View {
        let spacing = scale.length(Layout.hubDashboardItemSpacing)
        ViewThatFits(in: .horizontal) {
            HStack(spacing: spacing) { buttons }
            VStack(alignment: .leading, spacing: spacing) { buttons }
        }
    }

    private var buttons: some View {
        ForEach(actions, id: \.self) { action in
            Button {
                perform(action)
            } label: {
                Text(verbatim: title(action))
            }
            .buttonStyle(SessionsBoardReviewButtonStyle())
        }
    }

    private func title(_ action: HubDashboardAction) -> String {
        HubDashboardText.action(action, bundle: LocalizedBundle.bundle(for: locale), locale: locale)
    }

    private func perform(_ action: HubDashboardAction) {
        let (bundle, locale) = (LocalizedBundle.bundle(for: locale), locale)
        Task { await dashboard.perform(action, on: row, bundle: bundle, locale: locale) }
    }
}
