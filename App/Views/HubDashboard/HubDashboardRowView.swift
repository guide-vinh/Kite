import SwiftUI

/// One Supervisor on the Coordinator dashboard (HUBV2), in the sessions board row's shape: the mark, then its lines
/// (`HubDashboardRowHeader`, `HubDashboardRowLines`). A click selects it and shows its actions on a line under it
/// (no hover reveal, so nothing moves under the pointer); a Supervisor that does not run always shows Start
/// Supervisor. Every action is also in the context menu and the VoiceOver actions.
struct HubDashboardRowView: View {
    let row: HubSupervisorRow
    let dashboard: HubDashboardViewModel
    let now: Date
    @Environment(\.uiScale) private var scale
    @Environment(\.palette) private var palette
    @Environment(\.locale) private var locale

    private var isSelected: Bool {
        dashboard.selectedRowID == row.id
    }

    private var actions: [HubDashboardAction] {
        HubDashboardAction.actions(for: row, onCard: false)
    }

    /// The actions on the line under the row: all of them while selected, else Start Supervisor alone.
    private var shownActions: [HubDashboardAction] {
        isSelected ? actions : actions.filter { $0 == .start }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: scale.length(Layout.hubDashboardRowSpacing)) {
            HStack(alignment: .top, spacing: scale.length(Layout.hubDashboardRowSpacing)) {
                HubDashboardMark(state: row.state)
                VStack(alignment: .leading, spacing: scale.length(Layout.hubDashboardLineSpacing)) {
                    HubDashboardRowHeader(row: row, now: now)
                    HubDashboardRowLines(row: row)
                }
            }
            if !shownActions.isEmpty {
                HubDashboardActionsLine(row: row, actions: shownActions, dashboard: dashboard)
                    .padding(.leading, scale.length(Layout.hubDashboardActionsIndent))
            }
        }
        .padding(scale.length(Layout.hubDashboardRowPadding))
        .background {
            if isSelected {
                HubDashboardSelectionPlate()
            }
        }
        .contentShape(Rectangle())
        .onTapGesture {
            dashboard.selectedRowID = row.id
        }
        .contextMenu {
            ForEach(actions, id: \.self) { action in
                Button {
                    perform(action)
                } label: {
                    Text(verbatim: HubDashboardText.action(action, bundle: bundle, locale: locale))
                }
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : .isButton)
        .accessibilityActions {
            ForEach(actions, id: \.self) { action in
                Button {
                    perform(action)
                } label: {
                    Text(verbatim: HubDashboardText.action(action, bundle: bundle, locale: locale))
                }
            }
        }
    }

    private var bundle: Bundle {
        LocalizedBundle.bundle(for: locale)
    }

    private func perform(_ action: HubDashboardAction) {
        let (bundle, locale) = (bundle, locale)
        Task { await dashboard.perform(action, on: row, bundle: bundle, locale: locale) }
    }
}
