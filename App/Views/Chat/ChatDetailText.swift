import SwiftUI

/// A tool row's input or result text in a box, in the code font: its first `lineLimit` lines with a note when cut;
/// without a limit (a "Show All" result) the box scrolls past `Layout.chatFullResultMaxHeight`.
struct ChatDetailText: View {
    let content: ChatToolDetail.Content
    let lineLimit: Int?
    let codeFont: Font

    @Environment(\.palette) private var palette
    @Environment(\.uiScale) private var scale
    @Environment(\.locale) private var locale

    var body: some View {
        let bundle = LocalizedBundle.bundle(for: locale)
        switch content {
        case .loading:
            note(ChatText.loading(bundle: bundle, locale: locale))
        case .unavailable:
            note(ChatText.unavailable(bundle: bundle, locale: locale))
        case let .loaded(text, isCut):
            if let lineLimit {
                let capped = ChatTextCap.lines(text, max: lineLimit)
                box(capped.text)
                if capped.isCut || isCut {
                    note(ChatText.firstLines(lineLimit, bundle: bundle, locale: locale))
                }
            } else {
                ScrollView(.vertical) {
                    content(text)
                }
                .frame(maxHeight: scale.length(Layout.chatFullResultMaxHeight))
                .fixedSize(horizontal: false, vertical: true)
                .modifier(ChatDetailBox())
                if isCut {
                    note(ChatText.firstCharacters(Limits.chatFullResultCharacters, bundle: bundle, locale: locale))
                }
            }
        }
    }

    private func box(_ text: String) -> some View {
        content(text).modifier(ChatDetailBox())
    }

    private func content(_ text: String) -> some View {
        Text(verbatim: text)
            .font(codeFont)
            .foregroundStyle(palette.label)
            .textSelection(.enabled)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(scale.length(Layout.chatDetailPadding))
    }

    private func note(_ text: String) -> some View {
        Text(verbatim: text)
            .uiFont(Typography.chatSecondary)
            .foregroundStyle(palette.secondaryLabel)
            .fixedSize(horizontal: false, vertical: true)
    }
}
