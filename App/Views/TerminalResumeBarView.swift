import SwiftUI

/// The restored tab's Resume offer (G4, FR-TERM-94): a slim bar under its terminal in the exit bar's look (32 pt), the
/// agent's mark, which agent ran here when Kite quit, a Resume button (`BarButtonStyle`) and the grey "×" of every
/// notice. Non-blocking: the terminal keeps the keyboard, and nothing starts until Resume is clicked.
struct TerminalResumeBarView: View {
    let offer: TerminalAgentResume
    let onResume: () -> Void
    let onDismiss: () -> Void
    @Environment(\.uiScale) private var scale
    @Environment(\.palette) private var palette

    var body: some View {
        HStack(spacing: scale.length(Layout.spacingMedium)) {
            Image(systemName: offer.kind.markSymbol)
                .foregroundStyle(palette.secondaryLabel)
                .accessibilityHidden(true)
            message
                .foregroundStyle(palette.secondaryLabel)
                .lineLimit(Layout.terminalResumeBarLineLimit)
                .frame(maxWidth: .infinity, alignment: .leading)
            Button(action: onResume) {
                Text("terminal.resume.button", tableName: "Terminal")
            }
            .buttonStyle(BarButtonStyle()) // The title grows with the text size (G4 review).
            .accessibilityHint(Text(hintKey, tableName: "Terminal"))
            Button(action: onDismiss) {
                Image(systemName: SymbolName.dismiss)
                    .foregroundStyle(palette.asset(BannerView.dismissGlyphColor))
            }
            .buttonStyle(.borderless)
            .accessibilityLabel(Text("terminal.resume.dismiss", tableName: "Terminal"))
            .help(Text("terminal.resume.dismiss", tableName: "Terminal"))
        }
        .uiFont(Typography.callout)
        .padding(.horizontal, scale.length(Layout.spacingLarge))
        .padding(.vertical, scale.length(Layout.spacingXSmall)) // Room above and below a wrapped second line.
        .frame(minHeight: scale.length(Layout.barMinHeight))
        .background(Palette.barMaterial)
        .accessibilityElement(children: .contain)
    }

    private var message: Text {
        switch offer.kind {
        case .claude: Text("terminal.resume.message.claude", tableName: "Terminal")
        case .codex: Text("terminal.resume.message.codex", tableName: "Terminal")
        }
    }

    /// VoiceOver: whether Resume opens this session or the tool's session list.
    private var hintKey: LocalizedStringKey {
        offer.resumesByID ? "terminal.resume.hint.session" : "terminal.resume.hint.picker"
    }
}
