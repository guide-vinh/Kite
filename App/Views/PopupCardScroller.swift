import SwiftUI

/// The part of a card that scrolls when the card runs out of room (`PopupCardFit`): as tall as `content` up to
/// `maxHeight`, and it reports the height it took.
struct PopupCardScroller<Content: View>: View {
    let maxHeight: CGFloat
    let onHeightChange: (CGFloat) -> Void
    @ViewBuilder let content: Content

    var body: some View {
        ScrollView {
            content
        }
        .frame(maxHeight: maxHeight)
        .fixedSize(horizontal: false, vertical: true)
        .popupHeightChange(onHeightChange)
    }
}
