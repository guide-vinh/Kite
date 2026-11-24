import SwiftUI

/// A session row's first line (step 52), shared by the menu bar's panel and the sessions board (G3): the name (13
/// medium, `Label`, cut at its end), the state chip (`MenuBarStateChip`) and, at the end, the time of the last activity
/// (11, `SecondaryLabel`). VoiceOver reads the row's own label, not this.
struct MenuBarSessionNameLine: View {
    let row: MenuBarSessionRow
    let now: ContinuousClock.Instant
    @Environment(\.uiScale) private var scale
    @Environment(\.palette) private var palette
    @Environment(\.locale) private var locale

    var body: some View {
        HStack(spacing: scale.length(Layout.menuBarRowItemGap)) {
            Text(verbatim: row.name)
                .uiFont(Typography.menuBarRowTitle)
                .foregroundStyle(palette.label)
                .lineLimit(1)
                .truncationMode(.tail)
                .layoutPriority(1)
            MenuBarStateChip(state: row.state)
            Spacer(minLength: 0)
            if let since = row.since {
                Text(verbatim: MenuBarRowText.time(
                    since.duration(to: now), bundle: LocalizedBundle.bundle(for: locale), locale: locale
                ))
                .uiFont(Typography.menuBarRowDetail)
                .foregroundStyle(palette.secondaryLabel)
                .lineLimit(1)
                .fixedSize()
            }
        }
    }
}
