import SwiftUI

/// One AI session of the menu bar's panel (step 51): the mark (`MenuBarSessionMark`), the tab's title (13 medium,
/// `Label`) over its state and time ("Working · 2 min", 11, `SecondaryLabel`), and the pill's "needs you" mark
/// (`bell.fill` in `AccentText`) at the end while the session needs the user. The whole row is one button
/// (`MenuBarItemButtonStyle`: hover plate, no tooltip); VoiceOver reads agent, project, title, state and time.
struct MenuBarSessionRowView: View {
    let row: MenuBarSessionRow
    let now: ContinuousClock.Instant
    let onOpen: () -> Void
    @Environment(\.uiScale) private var scale
    @Environment(\.palette) private var palette
    @Environment(\.locale) private var locale

    var body: some View {
        let bundle = LocalizedBundle.bundle(for: locale)
        Button(action: onOpen) {
            HStack(spacing: scale.length(Layout.menuBarMarkGap)) {
                MenuBarSessionMark(state: row.state)
                VStack(alignment: .leading, spacing: scale.length(Layout.menuBarRowLineGap)) {
                    Text(verbatim: row.title)
                        .uiFont(Typography.menuBarRowTitle)
                        .foregroundStyle(palette.label)
                    Text(verbatim: MenuBarSessionText.detail(of: row, now: now, bundle: bundle, locale: locale))
                        .uiFont(Typography.menuBarRowDetail)
                        .foregroundStyle(palette.secondaryLabel)
                }
                .lineLimit(1)
                .truncationMode(.tail)
                Spacer(minLength: 0)
                if row.state == .needsYou {
                    Image(systemName: SymbolName.terminalBell)
                        .uiFont(Typography.terminalPillClaude)
                        .foregroundStyle(palette.accentText)
                }
            }
            .padding(.horizontal, scale.length(Layout.popupRowContentInset))
            .frame(height: scale.length(Layout.menuBarRowHeight))
        }
        .buttonStyle(MenuBarItemButtonStyle())
        .accessibilityLabel(Text(verbatim: MenuBarSessionText.accessibilityLabel(
            of: row, now: now, bundle: bundle, locale: locale
        )))
    }
}
