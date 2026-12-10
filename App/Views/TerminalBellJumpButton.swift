import SwiftUI

/// The maximized terminal header's bell button (`TerminalBellJump`), right after Maximize / Restore: the 24 × 24
/// panel icon button with the bell in the accent text colour. Click: makes the ringing project active in the window.
/// Tooltip and VoiceOver label: "Terminal bell in <project>".
struct TerminalBellJumpButton: View {
    let jump: TerminalBellJump
    @Environment(\.palette) private var palette

    var body: some View {
        let label = jump.label()
        Button {
            jump.activate()
        } label: {
            Image(systemName: SymbolName.terminalBell)
                .uiFont(Typography.terminalNewTab)
                .foregroundStyle(palette.accentText)
        }
        .buttonStyle(IconButtonStyle(surface: .panel))
        .accessibilityLabel(Text(verbatim: label))
        .help(label)
    }
}
