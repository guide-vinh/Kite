import EditorKit
import SwiftUI

/// "+24 −2" in a diff's header (spec §7).
struct DiffStatsView: View {
    let stats: DiffStats

    @Environment(\.uiScale) private var scale
    @Environment(\.palette) private var palette

    var body: some View {
        HStack(spacing: scale.length(Layout.breadcrumbGap)) {
            Text("git.diff.stats.added \(stats.added)", tableName: "Git")
                .foregroundStyle(palette.asset(.diffAddedText))
            Text("git.diff.stats.removed \(stats.removed)", tableName: "Git")
                .foregroundStyle(palette.asset(.diffRemovedText))
        }
        .uiFont(Typography.diffStats)
        .monospacedDigit()
        .fixedSize()
    }
}
