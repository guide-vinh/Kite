import CoreKit
import SwiftUI

/// A note from Claude Code itself (CHATVIEW): a local slash command and its output in the code font, a turn's
/// duration, an interruption, or an informational line; small and secondary.
struct ChatSystemNoteRow: View {
    let kind: ChatSystemNoteKind
    let text: String?
    let codeFont: Font

    @Environment(\.palette) private var palette
    @Environment(\.uiScale) private var scale
    @Environment(\.locale) private var locale

    var body: some View {
        let bundle = LocalizedBundle.bundle(for: locale)
        Group {
            switch kind {
            case .localCommand:
                HStack(alignment: .firstTextBaseline, spacing: scale.length(Layout.chatToolSpacing)) {
                    Image(systemName: SymbolName.chatSystemNote)
                        .frame(width: scale.length(Layout.chatToolIconWidth))
                        .accessibilityHidden(true)
                    Text(verbatim: text ?? "").font(codeFont)
                }
            case .commandOutput:
                Text(verbatim: ChatTextCap.lines(text ?? "", max: Limits.chatToolResultLines).text)
                    .font(codeFont)
                    .padding(.leading, scale.length(Layout.chatToolIconWidth) + scale.length(Layout.chatToolSpacing))
            case let .turnDuration(milliseconds):
                Text(verbatim: ChatText.worked(milliseconds: milliseconds, bundle: bundle, locale: locale))
            case .interruption:
                Text(verbatim: ChatText.interruptedByUser(bundle: bundle, locale: locale))
            case .informational:
                Text(verbatim: text ?? "")
            case let .other(subtype):
                Text(verbatim: text ?? subtype)
            }
        }
        .uiFont(Typography.chatSecondary)
        .foregroundStyle(palette.secondaryLabel)
        .textSelection(.enabled)
        .fixedSize(horizontal: false, vertical: true)
        .padding(.leading, scale.length(Layout.chatToolChevronWidth) + scale.length(Layout.chatToolSpacing))
    }
}
