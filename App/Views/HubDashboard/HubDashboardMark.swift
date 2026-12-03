import SwiftUI

/// A Supervisor's leading mark (HUBV2): the live session's agent mark with its working ring (`MenuBarSessionMark`), or
/// a quiet dashed circle when no tab runs it. Hidden from VoiceOver: the row's label says the state.
struct HubDashboardMark: View {
    let state: HubSupervisorState
    @Environment(\.uiScale) private var scale
    @Environment(\.palette) private var palette

    var body: some View {
        switch state {
        case let .working(progress):
            MenuBarSessionMark(state: .working(progress: progress), agent: .claude)
        case .needsYou:
            MenuBarSessionMark(state: .needsYou(reason: nil), agent: .claude)
        case .idle, .blocked:
            MenuBarSessionMark(state: .idle, agent: .claude)
        case .notOpen:
            Image(systemName: SymbolName.hubDashboardNotOpen)
                .uiFont(Typography.terminalPillClaude)
                .foregroundStyle(palette.disabledLabel)
                .frame(width: scale.length(Layout.menuBarMarkColumnWidth))
                .accessibilityHidden(true)
        }
    }
}
