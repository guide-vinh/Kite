import SwiftUI

/// One Quick Open result: the item's real icon, its name and its folder (secondary, head-truncated), with the matched
/// characters bold in the accent text colour (white on the selected row). VoiceOver reads "<name>, in <folder>"
/// ("…, folder, …" for a folder). The relative path's tooltip shows only while the name or the folder is cut
/// (`ListRowTooltip`, UX1-15).
struct QuickOpenRowView: View {
    let row: QuickOpenRow
    let isSelected: Bool
    let icons: FileIconStore
    @State private var isNameTruncated = false
    @State private var isFolderTruncated = false
    @Environment(\.uiScale) private var scale
    @Environment(\.palette) private var palette
    @Environment(\.locale) private var locale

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
        .padding(.horizontal, scale.length(Layout.popupRowContentInset))
        .frame(height: scale.length(Layout.quickOpenRowHeight))
        .background {
            PopupSelectionPlate(isSelected: isSelected)
        }
        .contentShape(Rectangle())
        .help(Text(verbatim: ListRowTooltip.quickOpenRow(
            row, isNameTruncated: isNameTruncated, isFolderTruncated: isFolderTruncated
        ) ?? ""))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: SearchText.quickOpenRowLabel(
            row, bundle: LocalizedBundle.bundle(for: locale), locale: locale
        )))
        .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : .isButton)
    }

    private var nameText: some View {
        name
            .foregroundStyle(isSelected ? palette.onSelection : palette.label)
            .lineLimit(1)
            .truncationMode(.tail)
            .layoutPriority(1)
            .readsTruncation(ideal: name, into: $isNameTruncated)
    }

    private var folderText: some View {
        folder
            .foregroundStyle(isSelected ? palette.onSelection : palette.secondaryLabel)
            .lineLimit(1)
            .truncationMode(.head)
            .readsTruncation(ideal: folder, into: $isFolderTruncated)
    }

    /// The name as set, before its line limit (also its natural width for the tooltip).
    private var name: some View {
        Text(HighlightedText.attributed(
            row.name,
            utf16Ranges: row.nameHighlights,
            highlight: highlight(Typography.popupRowTitle)
        ))
        .uiFont(Typography.popupRowTitle)
    }

    private var folder: some View {
        Text(HighlightedText.attributed(
            row.folder, utf16Ranges: row.folderHighlights, highlight: highlight(Typography.popupRowDetail)
        ))
        .uiFont(Typography.popupRowDetail)
    }

    private func highlight(_ token: FontToken) -> AttributeContainer {
        var container = AttributeContainer()
        container.font = scale.font(token).bold()
        container.foregroundColor = isSelected ? palette.onSelection : palette.accentText
        return container
    }
}
