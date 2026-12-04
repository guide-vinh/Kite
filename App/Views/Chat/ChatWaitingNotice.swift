import SwiftUI

/// Above the Chat composer while Claude Code waits for a choice in the terminal (a permission prompt, a menu or a
/// dialog, from its pid file's `waiting` status): the Chat cannot answer it, so the notice offers the terminal.
struct ChatWaitingNotice: View {
    let showTerminal: () -> Void

    @Environment(\.palette) private var palette
    @Environment(\.uiScale) private var scale
    @Environment(\.locale) private var locale

    var body: some View {
        let bundle = LocalizedBundle.bundle(for: locale)
        HStack(alignment: .firstTextBaseline, spacing: scale.length(Layout.chatFooterSpacing)) {
            Image(systemName: SymbolName.chatComposerWaiting)
                .accessibilityHidden(true)
            Text(verbatim: ChatComposerText.waiting(bundle: bundle, locale: locale))
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
            Button(ChatComposerText.showTerminal(bundle: bundle, locale: locale), action: showTerminal)
                .controlSize(.small)
        }
        .uiFont(Typography.chatSecondary)
        .foregroundStyle(palette.label)
        .padding(.horizontal, scale.length(Layout.chatHorizontalPadding))
        .padding(.vertical, scale.length(Layout.chatBarPadding))
        .background(palette.noticeBackground)
    }
}
