import CoreKit
import SwiftUI

/// An Edit's change as a small diff (CHATVIEW, design §5): removed lines red with "−", added lines green with "+",
/// context lines plain, in the code font, first `Limits.chatPatchLines` lines. Long lines wrap.
struct ChatPatchView: View {
    let patch: ChatEditPatch
    let codeFont: Font

    @Environment(\.palette) private var palette
    @Environment(\.uiScale) private var scale
    @Environment(\.locale) private var locale

    var body: some View {
        let shown = ChatDiffLines.lines(of: patch, limit: Limits.chatPatchLines)
        VStack(alignment: .leading, spacing: 0) {
            ForEach(Array(shown.lines.enumerated()), id: \.offset) { _, line in
                HStack(alignment: .firstTextBaseline, spacing: 0) {
                    Text(verbatim: marker(line.kind))
                        .frame(width: scale.length(Layout.chatDiffMarkerWidth), alignment: .leading)
                        .accessibilityHidden(true)
                    Text(verbatim: line.text)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                .font(codeFont)
                .foregroundStyle(color(line.kind))
                .background(background(line.kind))
            }
            if shown.isCut {
                Text(verbatim: ChatText.firstLines(
                    Limits.chatPatchLines, bundle: LocalizedBundle.bundle(for: locale), locale: locale
                ))
                .uiFont(Typography.chatSecondary)
                .foregroundStyle(palette.secondaryLabel)
                .padding(.top, scale.length(Layout.chatRowSpacing))
            }
        }
        .textSelection(.enabled)
        .padding(scale.length(Layout.chatDetailPadding))
        .modifier(ChatDetailBox())
    }

    private func marker(_ kind: ChatDiffLine.Kind) -> String {
        switch kind {
        case .added: "+"
        case .removed: "−"
        case .context, .hunkHeader: " "
        }
    }

    private func color(_ kind: ChatDiffLine.Kind) -> Color {
        switch kind {
        case .added: palette.diffAddedText
        case .removed: palette.diffRemovedText
        case .context: palette.label
        case .hunkHeader: palette.secondaryLabel
        }
    }

    private func background(_ kind: ChatDiffLine.Kind) -> Color {
        switch kind {
        case .added: palette.diffAddedBackground
        case .removed: palette.diffRemovedBackground
        case .context, .hunkHeader: palette.clear
        }
    }
}
