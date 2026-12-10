import SwiftUI

/// An API error or an item Kite cannot show yet (CHATVIEW): a symbol and a line, the error's text under it.
struct ChatNoticeRow: View {
    enum Style: Equatable {
        case apiError
        case unsupported(String)
    }

    let style: Style
    let text: String?

    @Environment(\.palette) private var palette
    @Environment(\.uiScale) private var scale
    @Environment(\.locale) private var locale

    var body: some View {
        let bundle = LocalizedBundle.bundle(for: locale)
        HStack(alignment: .firstTextBaseline, spacing: scale.length(Layout.chatToolSpacing)) {
            Image(systemName: style == .apiError ? SymbolName.chatApiError : SymbolName.chatUnsupported)
                .frame(width: scale.length(Layout.chatToolIconWidth))
                .foregroundStyle(style == .apiError ? palette.systemRed : palette.secondaryLabel)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: scale.length(Layout.chatRowSpacing)) {
                switch style {
                case .apiError:
                    Text(verbatim: ChatText.apiError(bundle: bundle, locale: locale))
                        .uiFont(Typography.chatToolName)
                        .foregroundStyle(palette.label)
                case let .unsupported(type):
                    Text(verbatim: ChatText.unsupported(type, bundle: bundle, locale: locale))
                        .uiFont(Typography.chatSecondary)
                        .foregroundStyle(palette.secondaryLabel)
                }
                if let text, !text.isEmpty {
                    Text(verbatim: text)
                        .uiFont(Typography.chatBody)
                        .foregroundStyle(palette.label)
                        .textSelection(.enabled)
                }
            }
            .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.leading, scale.length(Layout.chatToolChevronWidth) + scale.length(Layout.chatToolSpacing))
    }
}
