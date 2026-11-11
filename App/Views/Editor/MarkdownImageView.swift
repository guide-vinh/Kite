import EditorKit
import SwiftUI

/// An image of the Markdown preview: a local image inside the project is shown at most at its pixel size (narrower to
/// fit the preview); otherwise its alt text with the "image not loaded" mark, the reason as help text. The image is
/// decided and loaded when the view first appears (`MarkdownPreviewViewModel.loadImage(_:)`).
struct MarkdownImageView: View {
    let image: MarkdownImage
    let preview: MarkdownPreviewViewModel

    @Environment(\.palette) private var palette
    @Environment(\.uiScale) private var scale
    @Environment(\.locale) private var locale

    var body: some View {
        content
            .task(id: image.source) {
                await preview.loadImage(image)
            }
    }

    @ViewBuilder private var content: some View {
        switch preview.state(of: image) {
        case .loading:
            Text(verbatim: label)
                .uiFont(Typography.markdownBody)
                .foregroundStyle(palette.secondaryLabel)
        case let .loaded(decoded):
            Image(decorative: decoded.image, scale: 1)
                .resizable()
                .aspectRatio(contentMode: .fit)
                .frame(maxWidth: CGFloat(decoded.pixelWidth), alignment: .leading)
                .accessibilityLabel(Text(verbatim: label))
                .help(image.title ?? image.alt)
        case let .notLoaded(problem):
            HStack(alignment: .firstTextBaseline, spacing: scale.length(Layout.markdownImageMarkSpacing)) {
                Image(systemName: SymbolName.imageNotLoaded)
                    .accessibilityHidden(true)
                Text(verbatim: MarkdownInlineText.imageNotLoaded(
                    label, bundle: LocalizedBundle.bundle(for: locale), locale: locale
                ))
            }
            .uiFont(Typography.markdownBody)
            .foregroundStyle(palette.secondaryLabel)
            .help(problem.message(bundle: LocalizedBundle.bundle(for: locale), locale: locale))
        }
    }

    /// The alt text, or the destination's file name when the alt text is empty.
    private var label: String {
        image.alt.isEmpty ? (image.source.split(separator: "/").last.map(String.init) ?? image.source) : image.alt
    }
}
