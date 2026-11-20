import SwiftUI

/// A session row's leading mark (step 51), the terminal pill's: the agent's sparkle in `ClaudeBadge`, with the quiet
/// "working" ring around it while the agent works (`TerminalPillWorkingRing`: the percentage when known, else the
/// turning arc). Hidden from VoiceOver: the row's label says the state.
struct MenuBarSessionMark: View {
    let state: MenuBarSessionState
    @Environment(\.uiScale) private var scale
    @Environment(\.palette) private var palette

    var body: some View {
        Image(systemName: SymbolName.claudeSparkle)
            .uiFont(Typography.terminalPillClaude)
            .foregroundStyle(palette.claudeBadge)
            .overlay {
                if case let .working(progress) = state {
                    TerminalPillWorkingRing(progress: progress)
                }
            }
            .frame(width: scale.length(Layout.menuBarMarkColumnWidth))
            .accessibilityHidden(true)
    }
}
