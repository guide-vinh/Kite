import SwiftUI

/// The terminal's image viewer (G11, FR-TERM-100…102): a pane over the trailing side of the terminal panel
/// (`TerminalImageViewerPane`), so the terminal keeps its size and the running program is never resized. Its header
/// names the file and its place among the images the tab printed ("2 of 5"), with Previous, Next, Quick Look and
/// Close; under it the image preview (fit, zoom, pixel size) or a message. It takes the keyboard when the user opens
/// it: ← / → step, Esc closes and the terminal gets the keyboard back.
struct TerminalImageViewerView: View {
    let viewer: TerminalImageViewerViewModel

    @Environment(\.palette) private var palette
    @FocusState private var isFocused: Bool

    var body: some View {
        VStack(spacing: 0) {
            TerminalImageViewerHeader(viewer: viewer)
            Rectangle()
                .fill(palette.separator)
                .frame(height: Layout.markdownHairline)
            content
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .background(palette.contentBackground)
        .focusable()
        .focusEffectDisabled()
        .focused($isFocused)
        .onKeyPress(.leftArrow) {
            viewer.showPrevious()
            return .handled
        }
        .onKeyPress(.rightArrow) {
            viewer.showNext()
            return .handled
        }
        .onKeyPress(.escape) {
            viewer.close()
            return .handled
        }
        .onChange(of: viewer.focusRequest, initial: true) {
            isFocused = true
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Text("terminal.imageViewer.label", tableName: "Terminal"))
    }

    @ViewBuilder private var content: some View {
        if let image = viewer.image {
            ImagePreviewView(image: image)
                .id(image.url)
        } else if let message = viewer.message {
            TerminalImageViewerMessageView(message: message)
        } else {
            ProgressView()
                .controlSize(.small)
        }
    }
}
