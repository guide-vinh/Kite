import SwiftUI

/// "Amending a1b2c3d" in `SunText` (git spec §6), in the view's `\.locale`. The id is the point of the line: when the
/// words do not fit, they go and the glyph and the whole id stay. Accessibility always has the whole sentence.
struct CommitAmendingLabel: View {
    let shortOID: String
    @Environment(\.uiScale) private var scale
    @Environment(\.palette) private var palette
    @Environment(\.locale) private var locale

    var body: some View {
        ViewThatFits(in: .horizontal) {
            label(sentence)
            label(shortOID)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: sentence))
    }

    private var sentence: String {
        GitCommitText.amending(shortOID, bundle: LocalizedBundle.bundle(for: locale), locale: locale)
    }

    private func label(_ text: String) -> some View {
        HStack(alignment: .lastTextBaseline, spacing: scale.length(Layout.commitLineGap)) {
            Image(systemName: SymbolName.commitAmend)
                .uiFont(Typography.commitAmendingGlyph)
            Text(verbatim: text)
                .uiFont(Typography.commitAmending)
                .lineLimit(1)
                .fixedSize()
        }
        .foregroundStyle(palette.sunText)
    }
}
