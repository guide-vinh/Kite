import CoreKit
import SwiftUI

/// An expanded tool call (CHATVIEW, design §5): an Edit's small diff, the whole input (pretty JSON, first lines), and
/// the result's first lines with "Show All", which reads the whole text into the row (capped; there is no read-only
/// editor tab for text that is not a file).
struct ChatToolCallDetail: View {
    let call: ChatToolCall
    let detail: ChatToolDetail?
    let codeFont: Font
    let showAll: () -> Void

    @Environment(\.palette) private var palette
    @Environment(\.uiScale) private var scale
    @Environment(\.locale) private var locale

    var body: some View {
        let bundle = LocalizedBundle.bundle(for: locale)
        VStack(alignment: .leading, spacing: scale.length(Layout.chatRowSpacing)) {
            if let patch = call.editPatch {
                ChatPatchView(patch: patch, codeFont: codeFont)
            }
            if let input = detail?.input {
                caption(ChatText.input(bundle: bundle, locale: locale))
                ChatDetailText(content: input, lineLimit: Limits.chatToolInputLines, codeFont: codeFont)
            }
            if detail?.fullResult != nil || call.resultPreview != nil {
                caption(ChatText.result(bundle: bundle, locale: locale))
                result
            }
        }
    }

    @ViewBuilder private var result: some View {
        if let full = detail?.fullResult {
            ChatDetailText(content: full, lineLimit: nil, codeFont: codeFont)
        } else if let preview = call.resultPreview {
            ChatDetailText(
                content: .loaded(text: preview, isCut: false), lineLimit: Limits.chatToolResultLines, codeFont: codeFont
            )
            if call.resultRef != nil {
                Button(ChatText.showAll(bundle: LocalizedBundle.bundle(for: locale), locale: locale), action: showAll)
                    .buttonStyle(.link)
                    .uiFont(Typography.chatSecondary)
            }
        }
    }

    private func caption(_ text: String) -> some View {
        Text(verbatim: text)
            .uiFont(Typography.chatSecondary)
            .foregroundStyle(palette.secondaryLabel)
    }
}
