import SwiftUI

/// A code block: the text verbatim in the editor font, on the card color with a hairline border; long lines scroll
/// sideways instead of wrapping. Where the environment gives a copy action (the Chat view), a Copy button sits in its
/// top trailing corner and shows a check mark for a moment after a click.
struct MarkdownCodeBlockView: View {
    let text: String
    let codeFont: Font

    @Environment(\.palette) private var palette
    @Environment(\.uiScale) private var scale
    @Environment(\.locale) private var locale
    @Environment(\.markdownCodeCopy) private var copy
    @State private var copiedCount = 0
    @State private var showsCopied = false

    var body: some View {
        ScrollView(.horizontal) {
            Text(verbatim: text)
                .font(codeFont)
                .foregroundStyle(palette.label)
                .fixedSize(horizontal: true, vertical: true)
                .padding(scale.length(Layout.markdownCodePadding))
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(palette.cardBackground, in: RoundedRectangle(cornerRadius: Layout.markdownCodeCornerRadius))
        .overlay(
            RoundedRectangle(cornerRadius: Layout.markdownCodeCornerRadius)
                .strokeBorder(palette.separator, lineWidth: Layout.markdownHairline)
        )
        .overlay(alignment: .topTrailing) {
            if let copy {
                copyButton(copy)
            }
        }
    }

    private func copyButton(_ copy: MarkdownCodeCopyAction) -> some View {
        let title = ChatText.copyCode(bundle: LocalizedBundle.bundle(for: locale), locale: locale)
        return Button {
            copy(text)
            copiedCount += 1
        } label: {
            Image(systemName: showsCopied ? SymbolName.chatCopied : SymbolName.chatCopy)
                .foregroundStyle(palette.secondaryLabel)
                .padding(scale.length(Layout.chatDetailPadding))
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .help(title)
        .accessibilityLabel(Text(verbatim: title))
        .task(id: copiedCount) {
            guard copiedCount > 0 else {
                return
            }
            showsCopied = true
            do {
                try await Task.sleep(for: Timing.chatCopiedFeedback)
            } catch {
                return // A newer click restarted the feedback.
            }
            showsCopied = false
        }
    }
}
