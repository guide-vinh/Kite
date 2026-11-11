import SwiftUI

/// The image preview's bar: the image's size info (pixels and file size) leading; the zoom percentage and Zoom Out,
/// Zoom In, Actual Size and Zoom to Fit trailing, each with its name as help text and VoiceOver label, disabled when
/// it would change nothing. No keyboard shortcuts: ⌘+ / ⌘− / ⌘0 are the code font's zoom in Kite classic.
struct ImagePreviewToolbar: View {
    let image: ImagePreviewViewModel
    /// The area the image is fitted into.
    let area: CGSize

    @Environment(\.palette) private var palette
    @Environment(\.uiScale) private var scale
    @Environment(\.locale) private var locale

    var body: some View {
        HStack(spacing: scale.length(Layout.imagePreviewToolbarSpacing)) {
            Text(verbatim: ImagePreviewText.info(image.image, bundle: bundle, locale: locale))
                .lineLimit(1)
                .truncationMode(.middle)
            Spacer(minLength: 0)
            Text(verbatim: ImagePreviewText.zoom(image.scale(in: area), locale: locale))
                .monospacedDigit()
            button("preview.image.zoomOut", symbol: SymbolName.zoomOut, isEnabled: image.canZoomOut(in: area)) {
                image.zoomOut(in: area)
            }
            button("preview.image.zoomIn", symbol: SymbolName.zoomIn, isEnabled: image.canZoomIn(in: area)) {
                image.zoomIn(in: area)
            }
            button("preview.image.actualSize", isEnabled: image.canShowActualSize) {
                image.actualSize()
            } label: {
                Text(verbatim: ImagePreviewText.actualSizeMark)
                    .monospacedDigit()
            }
            button("preview.image.fit", symbol: SymbolName.zoomToFit, isEnabled: !image.zoom.isFit) {
                image.fit()
            }
        }
        .uiFont(Typography.imagePreviewInfo)
        .foregroundStyle(palette.secondaryLabel)
        .padding(scale.length(Layout.imagePreviewToolbarPadding))
        .background(palette.contentBackground)
    }

    private var bundle: Bundle {
        LocalizedBundle.bundle(for: locale)
    }

    private func button(
        _ title: String.LocalizationValue,
        symbol: String,
        isEnabled: Bool,
        action: @escaping () -> Void
    ) -> some View {
        button(title, isEnabled: isEnabled, action: action) {
            Image(systemName: symbol)
        }
    }

    /// A borderless bar button showing `label`, with its localized name as help text and VoiceOver label.
    private func button(
        _ title: String.LocalizationValue,
        isEnabled: Bool,
        action: @escaping () -> Void,
        @ViewBuilder label: () -> some View
    ) -> some View {
        let name = String(localized: title, table: "Preview", bundle: bundle, locale: locale)
        return Button(action: action, label: label)
            .buttonStyle(.borderless)
            .disabled(!isEnabled)
            .help(name)
            .accessibilityLabel(Text(verbatim: name))
    }
}
