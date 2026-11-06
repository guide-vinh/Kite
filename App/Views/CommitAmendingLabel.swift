import SwiftUI

/// "Amending a1b2c3d" in `SunText` (git spec §6). The id is the point of the line: when the words do not fit, they go
/// and the glyph and the whole id stay. Accessibility always has the whole sentence.
struct CommitAmendingLabel: View {
    let shortOID: String
    @Environment(\.uiScale) private var scale
    @Environment(\.palette) private var palette

    var body: some View {
        ViewThatFits(in: .horizontal) {
            label(GitCommitText.amending(shortOID))
            label(shortOID)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: GitCommitText.amending(shortOID)))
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
