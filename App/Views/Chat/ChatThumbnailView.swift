import CoreKit
import SwiftUI

/// One image thumbnail of a chat row: a placeholder of its final size while it decodes, the image once decoded (a
/// click opens it in the image viewer), or a mark when it cannot be shown.
struct ChatThumbnailView: View {
    let key: ChatImageKey
    let size: CGSize
    let name: String
    let chat: ChatViewModel

    @Environment(\.palette) private var palette
    @Environment(\.locale) private var locale

    var body: some View {
        content
            .frame(width: size.width, height: size.height)
            .clipShape(RoundedRectangle(cornerRadius: Layout.chatThumbnailCornerRadius))
            .overlay(
                RoundedRectangle(cornerRadius: Layout.chatThumbnailCornerRadius)
                    .strokeBorder(palette.separator, lineWidth: Layout.chatHairline)
            )
            .task(id: key) {
                await chat.images.load(key)?.value
            }
    }

    @ViewBuilder private var content: some View {
        let bundle = LocalizedBundle.bundle(for: locale)
        switch chat.images.state(of: key) {
        case let .loaded(decoded):
            Button {
                chat.openImage(key, name: name)
            } label: {
                Image(decorative: decoded.image, scale: 1)
                    .resizable()
                    .aspectRatio(contentMode: .fill)
            }
            .buttonStyle(.plain)
            .help(ChatText.openImage(bundle: bundle, locale: locale))
            .accessibilityLabel(Text(verbatim: name))
        case .unavailable:
            Image(systemName: SymbolName.imageNotLoaded)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .foregroundStyle(palette.secondaryLabel)
                .background(palette.cardBackground)
                .help(ChatText.imageUnavailable(bundle: bundle, locale: locale))
                .accessibilityLabel(Text(verbatim: ChatText.imageUnavailable(bundle: bundle, locale: locale)))
        case .loading, nil:
            palette.cardBackground
        }
    }
}
