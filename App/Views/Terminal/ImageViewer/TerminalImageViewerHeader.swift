import SwiftUI

/// The image viewer's header (G11): the file name (middle-truncated) and, with several images, its place ("2 of 5")
/// leading; Previous, Next, Quick Look and Close trailing. Each button has a visible symbol, its name as VoiceOver
/// label and help, and is disabled when it would do nothing. Esc and ← / → do the same from the keyboard.
struct TerminalImageViewerHeader: View {
    let viewer: TerminalImageViewerViewModel

    @Environment(\.palette) private var palette
    @Environment(\.uiScale) private var scale
    @Environment(\.locale) private var locale

    var body: some View {
        HStack(spacing: scale.length(Layout.terminalImageViewerHeaderSpacing)) {
            Text(verbatim: viewer.currentURL?.lastPathComponent ?? viewer.memoryImageName ?? "")
                .foregroundStyle(palette.label)
                .lineLimit(1)
                .truncationMode(.middle)
            if viewer.files.count > 1 {
                Text(verbatim: TerminalImageViewerText.position(
                    viewer.index + 1, of: viewer.files.count, bundle: bundle, locale: locale
                ))
                .monospacedDigit()
                .fixedSize()
            }
            Spacer(minLength: 0)
            button(.previous, symbol: SymbolName.imageViewerPrevious, isEnabled: viewer.canShowPrevious) {
                viewer.showPrevious()
            }
            button(.next, symbol: SymbolName.imageViewerNext, isEnabled: viewer.canShowNext) {
                viewer.showNext()
            }
            button(.quickLook, symbol: SymbolName.imageViewerQuickLook, isEnabled: viewer.currentURL != nil) {
                viewer.quickLookCurrent()
            }
            button(.close, symbol: SymbolName.imageViewerClose, isEnabled: true) {
                viewer.close()
            }
        }
        .uiFont(Typography.imagePreviewInfo)
        .foregroundStyle(palette.secondaryLabel)
        .padding(scale.length(Layout.terminalImageViewerHeaderPadding))
    }

    private var bundle: Bundle {
        LocalizedBundle.bundle(for: locale)
    }

    private func button(
        _ name: TerminalImageViewerText.Button, symbol: String, isEnabled: Bool, action: @escaping () -> Void
    ) -> some View {
        let title = name.title(bundle: bundle, locale: locale)
        return Button(action: action) {
            Image(systemName: symbol)
        }
        .buttonStyle(.borderless)
        .disabled(!isEnabled)
        .help(title)
        .accessibilityLabel(Text(verbatim: title))
    }
}
