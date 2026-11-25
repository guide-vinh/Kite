import SwiftUI

/// A session row's second line (step 52), shared by the menu bar's panel and the sessions board (G3): the context bar
/// when the window is known, with the context over time (`MenuBarContextSparkline`, G6) and, near the window, the
/// warning (`MenuBarNearWindowLabel`, G6), then "62% · 124k/200k · Opus 5.5 · Running Bash" (11, `SecondaryLabel`, cut
/// at its end) and, at the line's end, the project's branch (`AccentText`) when `branch` is given; the branch yields to
/// the text (`MenuBarBranchLineLayout`). VoiceOver reads the row's own label, not this.
struct MenuBarSessionContextLine: View {
    let row: MenuBarSessionRow
    /// The branch at the line's end; `nil` shows none.
    var branch: String?
    @Environment(\.uiScale) private var scale
    @Environment(\.palette) private var palette
    @Environment(\.locale) private var locale

    var body: some View {
        HStack(spacing: scale.length(Layout.menuBarRowItemGap)) {
            if let fraction = row.context?.fraction {
                MenuBarContextBar(fraction: fraction)
                if !row.contextHistory.isEmpty {
                    MenuBarContextSparkline(points: row.contextHistory)
                }
                if row.isNearWindow {
                    MenuBarNearWindowLabel(fraction: fraction)
                }
            }
            MenuBarBranchLineLayout(
                gap: scale.length(Layout.menuBarRowItemGap), minWidth: scale.length(Layout.menuBarBranchMinWidth),
                maxWidth: scale.length(Layout.menuBarBranchMaxWidth), pinsBranchToEnd: true
            ) {
                Text(verbatim: MenuBarRowText.secondLine(
                    of: row, bundle: LocalizedBundle.bundle(for: locale), locale: locale
                ))
                .uiFont(Typography.menuBarRowDetail)
                .foregroundStyle(palette.secondaryLabel)
                .lineLimit(1)
                .truncationMode(.tail)
                if let branch {
                    MenuBarBranchText(branch: branch, font: Typography.menuBarRowDetail, color: palette.accentText)
                }
            }
        }
    }
}
