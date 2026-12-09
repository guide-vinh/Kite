import SwiftUI

/// The agent's thinking (CHATVIEW, design §5): one "Thought" line with its length; the transcript's thinking text is
/// never read, so the row does not expand.
struct ChatThinkingRow: View {
    let characters: Int

    @Environment(\.palette) private var palette
    @Environment(\.uiScale) private var scale
    @Environment(\.locale) private var locale

    var body: some View {
        HStack(spacing: scale.length(Layout.chatToolSpacing)) {
            Image(systemName: SymbolName.chatThinking)
                .frame(width: scale.length(Layout.chatToolIconWidth))
                .accessibilityHidden(true)
            Text(verbatim: ChatText.thought(
                characters: characters, bundle: LocalizedBundle.bundle(for: locale), locale: locale
            ))
            .fixedSize(horizontal: false, vertical: true)
        }
        .uiFont(Typography.chatThinking)
        .foregroundStyle(palette.secondaryLabel)
        .padding(.leading, scale.length(Layout.chatToolChevronWidth) + scale.length(Layout.chatToolSpacing))
    }
}
