import SwiftUI

/// The sidebar header's branch line (11 pt, one line): the glyph and HEAD in `AccentText`, then "↑2 ↓1" and the
/// merge / rebase in progress in `SecondaryLabel`; or the folder glyph and "Not a git repository" in `SecondaryLabel`.
/// The HEAD text truncates in the middle; the counts never shrink. While the status is unknown (`nil`) the line keeps
/// its height, empty, so the navigator does not move when it arrives. One accessibility element; the full text is
/// also the tooltip.
struct SidebarBranchLineView: View {
    let line: SidebarBranchLine?
    @Environment(\.uiScale) private var scale
    @Environment(\.palette) private var palette

    var body: some View {
        if let line {
            content(line)
                .uiFont(Typography.sidebarBranchLine)
                .lineLimit(1)
                .help(Text(verbatim: line.accessibilityLabel))
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(Text(verbatim: line.accessibilityLabel))
        } else {
            Text(verbatim: " ") // Keeps the line's height.
                .uiFont(Typography.sidebarBranchLine)
                .accessibilityHidden(true)
        }
    }

    private func content(_ line: SidebarBranchLine) -> some View {
        let tint = line.isHead ? palette.accentText : palette.secondaryLabel
        return HStack(spacing: scale.length(Layout.sidebarBranchLineGap)) {
            Image(systemName: line.symbolName)
                .uiFont(Typography.sidebarBranchGlyph)
                .foregroundStyle(tint)
            Text(verbatim: line.title)
                .foregroundStyle(tint)
                .truncationMode(.middle)
            if let counts = line.counts {
                Text(verbatim: counts)
                    .monospacedDigit()
                    .foregroundStyle(palette.secondaryLabel)
                    .fixedSize()
            }
            if let operation = line.operation {
                Text(verbatim: operation)
                    .foregroundStyle(palette.secondaryLabel)
                    .truncationMode(.tail)
                    .layoutPriority(-1)
            }
        }
    }
}
