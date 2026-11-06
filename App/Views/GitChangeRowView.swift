import Foundation
import SwiftUI

/// One changed file (git spec §4; 24 pt at the Medium sidebar text size, `SidebarTypography`): the leading coloured
/// status letter (`StatusBadgeView`), the file type's SF Symbol (`FileTypeSymbol`), the file name (primary; renames
/// "old → new") and the folder (secondary, clipped at its trailing end). With `perform`, the row's actions appear at
/// the trailing end while the pointer is over it. `GitChangeRowLine` decides what gives way (`GitChangeRowFit`): the
/// name goes last. The full path is the tooltip. VoiceOver reads `accessibilityLabel`, whatever is on screen, and
/// offers the actions as custom actions.
struct GitChangeRowView: View {
    let row: GitChangeRow
    /// Runs a row action; `nil`: a row that only shows.
    var perform: ((GitChangeRowAction) -> Void)?
    /// Shows the actions without a pointer (`\.changesRowHoverOverride`, snapshot evidence).
    var isForcedHover = false
    @Environment(\.uiScale) private var scale
    @Environment(\.palette) private var palette
    @Environment(\.sidebarTypography) private var typography
    @Environment(\.backgroundProminence) private var backgroundProminence
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.changesRowFitProbe) private var fitProbe
    @State private var isHovered = false

    var body: some View {
        HStack(spacing: scale.length(Layout.rowInnerSpacing)) {
            StatusBadgeView(status: row.status, width: scale.length(letterColumn))
                .accessibilitySortPriority(Layout.trailingAccessibilitySortPriority)
            FileSymbolView(
                symbol: .file(named: (row.path as NSString).lastPathComponent),
                pointSize: scale.length(Layout.fileSymbolPointSize),
                frameSize: scale.length(Layout.mediumIconSize),
                isOnSelection: isSelected
            )
            line
        }
        .frame(minHeight: typography.changeRowHeight)
        .contentShape(Rectangle())
        .onHover { hovering in
            withAnimation(Motion.changeRowActions(reduceMotion: reduceMotion)) {
                isHovered = hovering
            }
        }
        .help(Text(verbatim: row.displayPath))
        .accessibilityElement(children: .combine)
        .accessibilityLabel(Text(verbatim: row.accessibilityLabel))
        .accessibilityActions {
            if let perform {
                ForEach(row.actions) { action in
                    Button(action.title) {
                        perform(action)
                    }
                }
            }
        }
    }

    private var line: some View {
        GitChangeRowLine(
            gap: scale.length(Layout.rowInnerSpacing),
            trailingGap: scale.length(Layout.rowInnerSpacing), // No wider: the name must not give way to blank space.
            rowID: row.rowID,
            probe: fitProbe
        ) {
            droppable(Text(verbatim: row.fileName).font(typography.body), color: palette.label, part: .name)
            if !row.directory.isEmpty {
                droppable(
                    Text(verbatim: row.directory).font(typography.secondary),
                    color: palette.secondaryLabel,
                    part: .path
                )
                Text(verbatim: row.directoryFloor)
                    .font(typography.secondary)
                    .lineLimit(1)
                    .hidden()
                    .layoutValue(key: GitChangeRowPart.self, value: .pathFloor)
            }
            if row.isSubmodule {
                droppable(
                    Text("git.change.submodule", tableName: "Workspace").uiFont(Typography.badgeLetter),
                    color: palette.secondaryLabel,
                    part: .tag
                )
            }
            if let perform, isHovered || isForcedHover {
                GitRowActionsView(row: row, perform: perform)
                    .transition(.opacity)
                    .layoutValue(key: GitChangeRowPart.self, value: .actions)
            }
        }
        .frame(maxWidth: .infinity)
    }

    /// One line of `text`, tail-truncated. It clips, so that at no width nothing of it shows, not even an ellipsis.
    private func droppable(_ text: some View, color: Color, part: GitChangeRowPart) -> some View {
        text
            .foregroundStyle(isSelected ? palette.onSelection : color)
            .lineLimit(1)
            .truncationMode(.tail)
            .frame(minWidth: 0, alignment: .leading)
            .clipped()
            .layoutValue(key: GitChangeRowPart.self, value: part)
    }

    private var isSelected: Bool {
        backgroundProminence == .increased
    }

    /// A conflict's letter sits on its 16 pt plate; the others in the 12 pt column.
    private var letterColumn: ScalableLength {
        row.status.letterPlateAsset == nil ? Layout.changeLetterColumn : Layout.statusBadgeSize
    }
}
