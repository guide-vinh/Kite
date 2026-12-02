import SwiftUI

/// A line above the Chat list: earlier messages not shown, or the file removed under an open view.
struct ChatNoticeBar: View {
    let text: String
    let symbol: String

    @Environment(\.palette) private var palette
    @Environment(\.uiScale) private var scale

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: scale.length(Layout.chatFooterSpacing)) {
            Image(systemName: symbol)
                .accessibilityHidden(true)
            Text(verbatim: text)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        .uiFont(Typography.chatSecondary)
        .foregroundStyle(palette.label)
        .padding(.horizontal, scale.length(Layout.chatHorizontalPadding))
        .padding(.vertical, scale.length(Layout.chatBarPadding))
        .background(palette.noticeBackground)
    }
}
