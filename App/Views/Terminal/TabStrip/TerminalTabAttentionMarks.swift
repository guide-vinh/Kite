import SwiftUI

/// The marks after a terminal tab's title: the lock while secure input is on at its password prompt (FR-TERM-88, in
/// the title's colour, its own tooltip says why), then the bell mark (`bell.fill` in `AccentText`, Q10), which is also
/// the "needs you" mark (step 50 A3): one symbol means "this tab wants you"; VoiceOver says which. After the title, so
/// they never compete with the state mark in front of it. Shared by the panel's pills and the editor strip's terminal
/// tabs (TERMTAB).
struct TerminalTabAttentionMarks: View {
    let tab: TerminalTab
    let showsSecureInput: Bool

    @Environment(\.palette) private var palette
    @Environment(\.locale) private var locale

    var body: some View {
        if showsSecureInput {
            Image(systemName: SymbolName.terminalSecureInput)
                .uiFont(Typography.terminalPillClaude)
                .accessibilityLabel(Text("terminal.tab.secureInput", tableName: "Terminal"))
                .help(Text("terminal.tab.secureInput.help", tableName: "Terminal"))
        }
        if let label = TerminalPillAgentMarks.attentionLabel(
            bellMarked: tab.bell.isMarked, state: tab.agentState,
            bundle: LocalizedBundle.bundle(for: locale), locale: locale
        ) {
            Image(systemName: SymbolName.terminalBell)
                .uiFont(Typography.terminalPillClaude)
                .foregroundStyle(palette.accentText)
                .accessibilityLabel(Text(verbatim: label))
        }
    }
}
