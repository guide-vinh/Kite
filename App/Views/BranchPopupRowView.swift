import SwiftUI

/// One branch row (git spec §2): the 24 pt plate (branch glyph; a check mark in `AccentText` on the current branch),
/// the name with the query bold and underlined, the "current" pill, the last commit's subject (one line,
/// middle-truncated) and the trailing relative date. Selected: `SelectionFill`, white text; during a merge or rebase
/// `BranchPopupRowLook` says otherwise. Hovered with the mouse: `CardBackground` (not while blocked, UX2-43). The
/// name's tooltip shows only while the name is truncated (`ListRowTooltip`, UX1-15).
struct BranchPopupRowView: View {
    let row: BranchPopupRow
    let isSelected: Bool
    let isBlocked: Bool
    @State private var isHovered = false
    @State private var isNameTruncated = false
    @Environment(\.uiScale) private var scale
    @Environment(\.palette) private var palette

    private var look: BranchPopupRowLook {
        BranchPopupRowLook(isSelected: isSelected, isCurrent: row.isCurrent, isBlocked: isBlocked)
    }

    private var isOnFill: Bool {
        look.usesSelectionColors
    }

    var body: some View {
        HStack(spacing: scale.length(Layout.branchPopupRowGap)) {
            PopupIconPlate(isSelected: isOnFill) {
                Image(systemName: row.isCurrent ? SymbolName.branchCurrent : SymbolName.branch)
                    .uiFont(Typography.branchRowGlyph)
                    .foregroundStyle(glyphColor)
            }
            VStack(alignment: .leading, spacing: 0) {
                HStack(spacing: scale.length(Layout.branchPopupPillGap)) {
                    name
                    if row.isCurrent {
                        currentPill
                    }
                }
                if !row.subject.isEmpty {
                    Text(verbatim: row.subject)
                        .uiFont(Typography.branchRowDetail)
                        .foregroundStyle(isOnFill ? palette.onSelection : palette.secondaryLabel)
                        .lineLimit(1)
                        .truncationMode(.middle)
                }
            }
            Spacer(minLength: 0)
            Text(verbatim: row.date)
                .uiFont(Typography.branchRowDetail)
                .foregroundStyle(dateColor)
                .lineLimit(1)
                .fixedSize()
        }
        .opacity(look.contentOpacity)
        .padding(.horizontal, scale.length(Layout.popupRowContentInset))
        .frame(height: scale.length(Layout.branchPopupRowHeight))
        .background { plate }
        .contentShape(Rectangle())
        .onHover { isHovered = $0 }
        .help(Text(verbatim: ListRowTooltip.branchRow(name: row.title, isNameTruncated: isNameTruncated) ?? ""))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: row.accessibilityLabel))
        .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : .isButton)
    }

    private var glyphColor: Color {
        if isOnFill {
            return palette.onSelection
        }
        return row.isCurrent ? palette.accentText : palette.secondaryLabel
    }

    private var dateColor: Color {
        isOnFill ? palette.onSelection.opacity(Layout.branchSelectedDateOpacity) : palette.secondaryLabel
    }

    private var name: some View {
        nameText
            .foregroundStyle(isOnFill ? palette.onSelection : palette.label)
            .lineLimit(1)
            .truncationMode(.middle)
            .readsTruncation(ideal: nameText, into: $isNameTruncated)
    }

    /// The name as set, before its line limit (also its natural width for the tooltip).
    private var nameText: some View {
        var highlight = AttributeContainer()
        highlight.font = scale.font(Typography.branchRowName).bold()
        highlight.underlineStyle = .single
        return Text(HighlightedText.attributed(row.title, utf16Ranges: row.highlights, highlight: highlight))
            .uiFont(Typography.branchRowName)
    }

    private var currentPill: some View {
        Text("git.branch.current", tableName: "Git")
            .uiFont(Typography.branchCurrentPill)
            .foregroundStyle(isOnFill ? palette.onSelection : palette.accentText)
            .fixedSize()
            .padding(.horizontal, scale.length(Layout.branchCurrentPillPadding))
            .frame(height: scale.length(Layout.branchCurrentPillHeight))
            .background(
                isOnFill ? palette.onSelection.opacity(Layout.popupSelectedPlateOpacity) : palette.accentSoft,
                in: Capsule()
            )
    }

    @ViewBuilder private var plate: some View {
        switch look.selection {
        case .focused:
            PopupSelectionPlate(isSelected: true)
        case .unfocused:
            cursorPlate
        case .none:
            if isHovered, look.showsHoverPlate {
                plateShape
                    .fill(palette.cardBackground)
                    .padding(.horizontal, scale.length(Layout.popupRowInset))
            }
        }
    }

    /// The keyboard cursor while ↩ cannot act: the selected (unfocused) chip of spec line 72.
    private var cursorPlate: some View {
        plateShape
            .fill(palette.pressedFill)
            .overlay {
                plateShape.strokeBorder(palette.panelStroke, lineWidth: Layout.panelStrokeWidth)
            }
            .shadow(color: palette.chipShadow, radius: Elevation.chip.layerRadius, y: Elevation.chip.offsetY)
            .padding(.horizontal, scale.length(Layout.popupRowInset))
    }

    private var plateShape: RoundedRectangle {
        RoundedRectangle(cornerRadius: Layout.Radius.group, style: .continuous)
    }
}
