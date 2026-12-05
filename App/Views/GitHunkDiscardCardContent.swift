import CoreKit
import SwiftUI

/// The hunk discard card's inside (HUNKS): the file discard card's parts (`BranchCardHeader`, the strip,
/// `BranchCardButtons`) with the hunk's changed lines in the strip, so the user sees exactly what is lost.
struct GitHunkDiscardCardContent: View {
    let request: GitHunkDiscardRequest
    let cancel: () -> Void
    let confirm: () -> Void
    @Environment(\.uiScale) private var scale
    @Environment(\.palette) private var palette
    @Environment(\.locale) private var locale

    var body: some View {
        VStack(alignment: .leading, spacing: scale.length(Layout.branchCardSpacing)) {
            BranchCardHeader(
                symbol: SymbolName.changeDiscardCard,
                tint: palette.asset(.statusDeletedText),
                title: request.title(locale: locale)
            )
            strip
            Text(verbatim: request.message(locale: locale))
                .uiFont(Typography.branchCardBody)
                .foregroundStyle(palette.secondaryLabel)
                .fixedSize(horizontal: false, vertical: true)
            BranchCardButtons(cancel: cancel) {
                Button(action: confirm) {
                    Text(verbatim: request.action(locale: locale))
                }
                .buttonStyle(DestructiveButtonStyle())
            }
        }
        .padding(scale.length(Layout.branchCardPadding))
    }

    private var changed: [GitDiffLine] {
        request.hunk.lines.filter { $0.kind != .context }
    }

    private var strip: some View {
        ScrollView(.vertical) {
            LazyVStack(alignment: .leading, spacing: 0) {
                ForEach(Array(changed.enumerated()), id: \.offset) { _, line in
                    row(line)
                }
            }
        }
        .frame(height: scale.length(Layout.hunkDiscardPreviewRowHeight) * visibleRows)
        .clipShape(RoundedRectangle(cornerRadius: Layout.Radius.group, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: Layout.Radius.group, style: .continuous)
                .strokeBorder(palette.asset(.panelStroke))
        }
        .accessibilityElement(children: .combine)
    }

    private var visibleRows: CGFloat {
        CGFloat(min(max(changed.count, 1), Limits.hunkDiscardPreviewRows))
    }

    private func row(_ line: GitDiffLine) -> some View {
        HStack(spacing: 0) {
            Text(verbatim: line.kind == .addition ? "+" : "−")
                .frame(width: scale.length(Layout.diffSignColumnWidth))
                .accessibilityHidden(true)
            Text(verbatim: line.text)
                .lineLimit(1)
                .truncationMode(.tail)
            Spacer(minLength: 0)
        }
        .uiFont(Typography.popupMatchLine)
        .foregroundStyle(palette.label)
        .frame(height: scale.length(Layout.hunkDiscardPreviewRowHeight))
        .background(palette.asset(line.kind == .addition ? .diffAddedBackground : .diffRemovedBackground))
    }
}
