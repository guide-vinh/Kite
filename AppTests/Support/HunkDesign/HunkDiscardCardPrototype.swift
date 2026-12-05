import CoreKit
@testable import Kite
import SwiftUI

/// The hunk discard card (HUNKS design render; not used by the app): the discard card's parts (`BranchCardHeader`,
/// the strip, `BranchCardButtons`) with the hunk's own lines in the strip, so the user sees exactly what is lost.
/// Cancel is the default (↩ and esc cancel, as for the file discard card).
struct HunkDiscardCardPrototype: View {
    let hunk: GitDiffHunk
    let fileName: String
    @Environment(\.uiScale) private var scale
    @Environment(\.palette) private var palette
    @Environment(\.locale) private var locale

    private var text: HunkDesignText {
        HunkDesignText(locale: locale)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: scale.length(Layout.branchCardSpacing)) {
            BranchCardHeader(
                symbol: SymbolName.changeDiscardCard,
                tint: palette.asset(.statusDeletedText),
                title: text.discardTitle
            )
            strip
            Text(verbatim: text.discardMessage(
                from: hunk.newStart, to: hunk.newStart + max(hunk.newCount, 1) - 1, file: fileName
            ))
            .uiFont(Typography.branchCardBody)
            .foregroundStyle(palette.secondaryLabel)
            .fixedSize(horizontal: false, vertical: true)
            BranchCardButtons(cancel: {}) {
                Button {} label: {
                    Text(verbatim: text.discardAction)
                }
                .buttonStyle(DestructiveButtonStyle())
            }
        }
        .padding(scale.length(Layout.branchCardPadding))
    }

    /// The hunk's changed lines with a little context, as the diff shows them.
    private var strip: some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(Array(previewLines.enumerated()), id: \.offset) { _, line in
                HStack(spacing: 0) {
                    Text(verbatim: sign(line.kind))
                        .frame(width: scale.length(Layout.diffSignColumnWidth))
                    Text(verbatim: line.text)
                        .lineLimit(1)
                        .truncationMode(.tail)
                    Spacer(minLength: 0)
                }
                .uiFont(Typography.popupMatchLine)
                .foregroundStyle(palette.label)
                .frame(height: scale.length(HunkDesignLayout.previewRowHeight))
                .background(background(line.kind))
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: Layout.Radius.group, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: Layout.Radius.group, style: .continuous)
                .strokeBorder(palette.asset(.panelStroke))
        }
        .accessibilityElement(children: .combine)
    }

    private var previewLines: [GitDiffLine] {
        let changed = hunk.lines.filter { $0.kind != .context }
        return Array(changed.prefix(HunkDesignLayout.previewRows))
    }

    private func sign(_ kind: GitDiffLineKind) -> String {
        switch kind {
        case .addition: "+"
        case .deletion: "−"
        case .context: " "
        }
    }

    private func background(_ kind: GitDiffLineKind) -> Color {
        switch kind {
        case .addition: palette.asset(.diffAddedBackground)
        case .deletion: palette.asset(.diffRemovedBackground)
        case .context: palette.contentBackground
        }
    }
}
