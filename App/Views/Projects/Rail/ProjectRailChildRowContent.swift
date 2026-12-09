import SwiftUI

/// The expanded rail's child row (G5-C): a linked worktree under its main repository's row, indented, the
/// branch glyph in place of the avatar, the branch as its name over the row's second line (the changes or the running
/// job, else "worktree"), and the same trailing status glyphs; the same plate states, focus ring and active bar as an
/// ordinary row (`ProjectRailRowContent`).
struct ProjectRailChildRowContent: View {
    let item: ProjectRailItem
    let worktree: ProjectRailEntry.Worktree
    let isCurrent: Bool
    let isHovered: Bool
    let isPressed: Bool
    let isFocused: Bool
    @Environment(\.uiScale) private var scale
    @Environment(\.palette) private var palette
    @Environment(\.locale) private var locale

    var body: some View {
        HStack(spacing: 0) {
            Image(systemName: SymbolName.navigatorChanges)
                .resizable()
                .scaledToFit()
                .foregroundStyle(palette.secondaryLabel)
                .frame(width: scale.length(Layout.projectRailRowGlyphSize))
                .frame(width: scale.length(Layout.projectRailChildRowGlyphBox))
                .padding(.leading, scale.length(Layout.projectRailRowAvatarInset) + indent)
            texts
                .padding(.leading, scale.length(Layout.projectRailRowAvatarGap))
                .padding(.trailing, scale.length(Layout.projectRailRowTrailingPadding))
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .frame(width: scale.length(Layout.projectRailRowPlateWidth), height: scale.length(Layout.projectRailTileHeight))
        .background {
            ProjectRailPlateView(plate: plate, shape: plateShape)
        }
        .overlay {
            if isFocused {
                plateShape.strokeBorder(palette.accent, lineWidth: Layout.projectRailFocusRingWidth)
            }
        }
        .frame(width: scale.length(Layout.projectRailExpandedWidth), height: scale.length(Layout.projectRailTileHeight))
        .overlay(alignment: .leading) {
            if isCurrent {
                ProjectRailActiveBar()
            }
        }
        .contentShape(Rectangle())
    }

    private var indent: CGFloat {
        scale.length(Layout.projectRailChildRowIndent)
    }

    private var texts: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 0) {
                Text(verbatim: worktree.branch)
                    .uiFont(isCurrent ? Typography.railRowNameCurrent : Typography.railRowName)
                    .foregroundStyle(palette.label)
                    .frame(maxWidth: .infinity, alignment: .leading)
                ProjectRailRowGlyphs(item: item)
                    .padding(.leading, scale.length(Layout.projectRailRowGlyphsGap))
            }
            Text(verbatim: ProjectRailRowDetail.worktreeText(
                for: item, bundle: LocalizedBundle.bundle(for: locale), locale: locale
            ))
            .uiFont(Typography.railRowDetail)
            .foregroundStyle(plate.usesLabelForSecondaryText ? palette.label : palette.secondaryLabel)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .lineLimit(1)
        .truncationMode(.tail)
    }

    private var plate: ProjectRailPlate {
        .resolve(isCurrent: isCurrent, isHovered: isHovered, isPressed: isPressed)
    }

    private var plateShape: RoundedRectangle {
        RoundedRectangle(cornerRadius: Layout.Radius.railButton, style: .continuous)
    }
}
