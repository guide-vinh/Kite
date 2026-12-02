import CoreKit
import SwiftUI

/// A row's image thumbnails (CHATVIEW, design §4), left-aligned and wrapping. Each reserves its size before it is
/// decoded (from the image header for transcript images), so the row never changes height when one arrives.
struct ChatThumbnailStrip: View {
    let images: [ChatImageKey]
    /// The transcript references of `images` (their pixel sizes), empty for files.
    let refs: [ChatImageRef]
    let chat: ChatViewModel

    @Environment(\.uiScale) private var scale

    var body: some View {
        let flow = ChatFlowLayout(spacing: scale.length(Layout.chatThumbnailSpacing))
        flow {
            ForEach(Array(images.enumerated()), id: \.offset) { index, key in
                ChatThumbnailView(
                    key: key, size: size(at: index), name: ChatImageNames.name(of: key, index: index), chat: chat
                )
            }
        }
    }

    private func size(at index: Int) -> CGSize {
        let maxSide = scale.length(Layout.chatThumbnailMaxSide)
        let minSide = scale.length(Layout.chatThumbnailMinSide)
        guard refs.indices.contains(index) else {
            return ChatThumbnailSize.size(pixelWidth: nil, pixelHeight: nil, maxSide: maxSide, minSide: minSide)
        }
        return ChatThumbnailSize.size(of: refs[index], maxSide: maxSide, minSide: minSide)
    }
}
