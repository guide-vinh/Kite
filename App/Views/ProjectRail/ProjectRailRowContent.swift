import SwiftUI

/// An expanded row's drawing (212 × 40, render 03): the 3 × 20 accent bar flush with the rail's left edge when current;
/// the 200 × 40 plate (radius 9) at x 6 in the tile's states (pressed, current, hovered; focus ring); the 32 pt avatar;
/// the name (13 medium, semibold when current) over the second line (`ProjectRailRowDetail`, 11 secondary; `Label` on
/// the pressed / current plate), both truncating at
/// the tail; the status glyphs 6 pt apart (dirty dot, terminal, Claude sparkle) end the name's line only, so the second
/// line runs to the plate's trailing padding (RAILPOLISH). No corner badges on the avatar here.
struct ProjectRailRowContent: View {
    let item: ProjectRailItem
    let isCurrent: Bool
    let isHovered: Bool
    let isPressed: Bool
    let isFocused: Bool
    /// G5-C: a linked worktree whose main repository is not open: its row names "harbor · ai-session-1" after the
    /// branch glyph, and its second line
    /// says "worktree".
    var worktree: ProjectRailEntry.Worktree?
    @Environment(\.uiScale) private var scale
    @Environment(\.palette) private var palette
    @Environment(\.locale) private var locale

    var body: some View {
        HStack(spacing: 0) {
            ProjectRailAvatarView(
                initials: item.initials,
                avatar: item.avatar,
                size: scale.length(Layout.projectRailAvatarSize),
                projectURL: item.url
            )
            .padding(.leading, scale.length(Layout.projectRailRowAvatarInset))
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

    /// The title line (name, then the status glyphs at the trailing edge) over the second line, which takes the row's
    /// whole text width: the glyphs sit beside the name only, so a current row's branch is not cut short by them.
    private var texts: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 0) {
                HStack(spacing: scale.length(Layout.spacingXXSmall)) {
                    if worktree != nil {
                        Image(systemName: SymbolName.navigatorChanges)
                            .uiFont(Typography.railRowDetail)
                            .foregroundStyle(palette.secondaryLabel)
                    }
                    Text(verbatim: name)
                        .uiFont(isCurrent ? Typography.railRowNameCurrent : Typography.railRowName)
                        .foregroundStyle(palette.label)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                ProjectRailRowGlyphs(item: item)
                    .padding(.leading, scale.length(Layout.projectRailRowGlyphsGap))
            }
            Text(verbatim: detail)
                .uiFont(Typography.railRowDetail)
                .foregroundStyle(plate.usesLabelForSecondaryText ? palette.label : palette.secondaryLabel)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .lineLimit(1)
        .truncationMode(.tail)
    }

    private var bundle: Bundle {
        LocalizedBundle.bundle(for: locale)
    }

    private var name: String {
        guard let worktree else { return item.name }
        return ProjectRailRowDetail.worktreeName(worktree, bundle: bundle, locale: locale)
    }

    private var detail: String {
        worktree == nil
            ? ProjectRailRowDetail.text(for: item, bundle: bundle, locale: locale)
            : ProjectRailRowDetail.worktreeText(for: item, bundle: bundle, locale: locale)
    }

    /// Pressed, then current, then hovered (as the collapsed tile).
    private var plate: ProjectRailPlate {
        .resolve(isCurrent: isCurrent, isHovered: isHovered, isPressed: isPressed)
    }

    private var plateShape: RoundedRectangle {
        RoundedRectangle(cornerRadius: Layout.Radius.railButton, style: .continuous)
    }
}
