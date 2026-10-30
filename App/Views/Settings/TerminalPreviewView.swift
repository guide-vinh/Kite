import AppKit
import CoreKit
import SwiftUI

/// A few lines of sample shell output (`TerminalPreviewSample`) drawn in the chosen terminal font and in the colours
/// of `theme`'s terminal palette for the current appearance. Pure SwiftUI drawing: no shell runs.
struct TerminalPreviewView: View {
    let theme: ThemeID
    let fontName: String
    let fontSize: Double
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let palette = KiteTheme.terminalTheme(for: theme, colorScheme: colorScheme)
        VStack(alignment: .leading, spacing: Layout.terminalPreviewLineSpacing) {
            ForEach(Array(TerminalPreviewSample.lines.enumerated()), id: \.offset) { _, line in
                HStack(spacing: 0) {
                    ForEach(Array(line.enumerated()), id: \.offset) { _, segment in
                        Text(verbatim: segment.text)
                            .foregroundStyle(Color(terminalColor: TerminalPreviewSample.color(
                                of: segment.ink,
                                in: palette
                            )))
                    }
                }
                .lineLimit(1)
            }
        }
        .font(font)
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(Layout.terminalPreviewPadding)
        .background(
            Color(terminalColor: palette.background),
            in: RoundedRectangle(cornerRadius: Layout.terminalPreviewCornerRadius)
        )
        .clipShape(RoundedRectangle(cornerRadius: Layout.terminalPreviewCornerRadius))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("settings.terminal.preview.accessibility", tableName: "Settings"))
    }

    /// The chosen font at the chosen size; a name that is not installed falls back to the monospaced system font, as
    /// the terminal itself does.
    private var font: Font {
        let size = CGFloat(fontSize)
        let nsFont = NSFont(name: fontName, size: size) ?? NSFont.monospacedSystemFont(ofSize: size, weight: .regular)
        return Font(nsFont)
    }
}
