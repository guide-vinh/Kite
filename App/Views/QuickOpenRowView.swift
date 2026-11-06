import SwiftUI

/// One Quick Open result: the item's real icon, its name and its folder (secondary, head-truncated), with the matched
/// characters bold in the accent text colour (white on the selected row). VoiceOver reads "<name>, in <folder>"
/// ("…, folder, …" for a folder).
struct QuickOpenRowView: View {
    let row: QuickOpenRow
    let isSelected: Bool
    let icons: FileIconStore
    @Environment(\.uiScale) private var scale
    @Environment(\.palette) private var palette

    var body: some View {
        HStack(spacing: scale.length(Layout.rowInnerSpacing)) {
            PopupIconPlate(isSelected: isSelected) {
                FileIconView(
                    source: .icon(row.isDirectory ? .folder : FileIconSource.fileType(ofName: row.name)),
                    size: scale.length(Layout.mediumIconSize),
                    store: icons,
                    isOnSelection: isSelected
                )
            }
            nameText
            if !row.folder.isEmpty {
                folderText
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, Layout.popupRowContentInset)
        .frame(height: Layout.quickOpenRowHeight)
        .background {
            PopupSelectionPlate(isSelected: isSelected)
        }
        .contentShape(Rectangle())
        .help(Text(verbatim: row.relativePath))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: SearchText.quickOpenRowLabel(row)))
        .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : .isButton)
    }

    private var nameText: some View {
        Text(HighlightedText.attributed(
            row.name,
            utf16Ranges: row.nameHighlights,
            highlight: highlight(Typography.popupRowTitle)
        ))
        .font(Typography.popupRowTitle)
        .foregroundStyle(isSelected ? palette.onSelection : palette.label)
        .lineLimit(1)
        .truncationMode(.tail)
        .layoutPriority(1)
    }

    private var folderText: some View {
        Text(HighlightedText.attributed(
            row.folder, utf16Ranges: row.folderHighlights, highlight: highlight(Typography.popupRowDetail)
        ))
        .font(Typography.popupRowDetail)
        .foregroundStyle(isSelected ? palette.onSelection : palette.secondaryLabel)
        .lineLimit(1)
        .truncationMode(.head)
    }

    private func highlight(_ font: Font) -> AttributeContainer {
        var container = AttributeContainer()
        container.font = font.bold()
        container.foregroundColor = isSelected ? palette.onSelection : palette.accentText
        return container
    }
}
