import SwiftUI

/// A message shown instead of an image: a symbol and the text, centred and readable in light and dark.
struct TerminalImageViewerMessageView: View {
    let message: TerminalImageViewerMessage

    @Environment(\.palette) private var palette
    @Environment(\.uiScale) private var scale
    @Environment(\.locale) private var locale

    var body: some View {
        VStack(spacing: scale.length(Layout.terminalImageViewerMessageSpacing)) {
            Image(systemName: SymbolName.imageNotLoaded)
                .imageScale(.large)
            Text(verbatim: message.text(bundle: LocalizedBundle.bundle(for: locale), locale: locale))
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
        }
        .uiFont(Typography.imagePreviewInfo)
        .foregroundStyle(palette.secondaryLabel)
        .padding(scale.length(Layout.terminalImageViewerMessagePadding))
    }
}
