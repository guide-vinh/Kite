import SwiftUI

/// The images waiting in the Chat composer (CHATIMAGE), above its field: a thumbnail each, with a remove (x) button
/// at its corner and a VoiceOver label (the file's name, or "Pasted image 2"). Scrolls sideways when they overflow.
struct ChatComposerAttachmentsView: View {
    let attachments: [ChatImageAttachment]
    let remove: (ChatImageAttachment.ID) -> Void

    @Environment(\.palette) private var palette
    @Environment(\.uiScale) private var scale
    @Environment(\.locale) private var locale

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: scale.length(Layout.chatComposerSpacing)) {
                ForEach(Array(attachments.enumerated()), id: \.element.id) { index, attachment in
                    thumbnail(attachment, number: pastedNumber(before: index))
                }
            }
            .padding(.top, offset)
            .padding(.trailing, offset)
        }
    }

    private func thumbnail(_ attachment: ChatImageAttachment, number: Int) -> some View {
        let label = ChatComposerText.imageLabel(
            fileName: attachment.fileName, index: number, bundle: bundle, locale: locale
        )
        return picture(attachment)
            .frame(width: side, height: side)
            .clipShape(RoundedRectangle(cornerRadius: Layout.chatComposerThumbnailCornerRadius))
            .overlay {
                RoundedRectangle(cornerRadius: Layout.chatComposerThumbnailCornerRadius)
                    .strokeBorder(palette.separator, lineWidth: Layout.chatHairline)
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(label)
            .accessibilityAddTraits(.isImage)
            .help(label)
            .overlay(alignment: .topTrailing) {
                removeButton(attachment)
            }
    }

    @ViewBuilder
    private func picture(_ attachment: ChatImageAttachment) -> some View {
        if let image = attachment.thumbnail {
            Image(decorative: image, scale: 1)
                .resizable()
                .scaledToFill()
        } else {
            Image(systemName: SymbolName.chatComposerImageFallback)
                .foregroundStyle(palette.secondaryLabel)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(palette.cardBackground)
        }
    }

    private func removeButton(_ attachment: ChatImageAttachment) -> some View {
        Button {
            remove(attachment.id)
        } label: {
            Image(systemName: SymbolName.chatComposerRemoveImage)
                .resizable()
                .scaledToFit()
                .frame(width: removeSide, height: removeSide)
                .symbolRenderingMode(.palette)
                .foregroundStyle(palette.contentBackground, palette.secondaryLabel)
        }
        .buttonStyle(.plain)
        .offset(x: offset, y: -offset)
        .help(ChatComposerText.removeImage(bundle: bundle, locale: locale))
        .accessibilityLabel(ChatComposerText.removeImage(bundle: bundle, locale: locale))
    }

    /// The number of a pasted image among the pasted ones (1-based), for its label.
    private func pastedNumber(before index: Int) -> Int {
        attachments[...index].filter { $0.fileName == nil }.count
    }

    private var side: CGFloat {
        scale.length(Layout.chatComposerThumbnailSide)
    }

    private var removeSide: CGFloat {
        scale.length(Layout.chatComposerThumbnailRemoveSide)
    }

    private var offset: CGFloat {
        scale.length(Layout.chatComposerThumbnailRemoveOffset)
    }

    private var bundle: Bundle {
        LocalizedBundle.bundle(for: locale)
    }
}
