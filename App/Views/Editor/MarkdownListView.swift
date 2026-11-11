import EditorKit
import SwiftUI

/// A bullet, ordered or task list: a marker column (bullet, number or check box) and each item's blocks, so nested
/// lists indent by one marker column per level.
struct MarkdownListView: View {
    /// The bullet of unordered items.
    private static let bullet = "•"

    let list: MarkdownList
    let preview: MarkdownPreviewViewModel
    let codeFont: Font

    @Environment(\.palette) private var palette
    @Environment(\.uiScale) private var scale

    var body: some View {
        VStack(alignment: .leading, spacing: scale.length(Layout.markdownListSpacing)) {
            ForEach(Array(list.items.enumerated()), id: \.offset) { offset, item in
                HStack(alignment: .firstTextBaseline, spacing: scale.length(Layout.markdownListSpacing)) {
                    marker(for: item, at: offset)
                        .uiFont(Typography.markdownBody)
                        .frame(width: scale.length(Layout.markdownListMarkerWidth), alignment: .trailing)
                    MarkdownBlocksView(blocks: item.blocks, preview: preview, codeFont: codeFont)
                }
            }
        }
    }

    @ViewBuilder private func marker(for item: MarkdownListItem, at offset: Int) -> some View {
        if let isChecked = item.isChecked {
            Image(systemName: isChecked ? SymbolName.taskDone : SymbolName.taskOpen)
                .foregroundStyle(isChecked ? palette.accent : palette.secondaryLabel)
                .accessibilityLabel(Text(
                    isChecked ? "preview.markdown.task.done" : "preview.markdown.task.open", tableName: "Preview"
                ))
        } else if list.isOrdered {
            Text(verbatim: "\(list.start + offset).")
                .monospacedDigit()
                .foregroundStyle(palette.secondaryLabel)
        } else {
            Text(verbatim: Self.bullet)
                .foregroundStyle(palette.secondaryLabel)
        }
    }
}
