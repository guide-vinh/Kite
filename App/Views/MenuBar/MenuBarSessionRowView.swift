import SwiftUI

/// One AI session of the menu bar's panel (steps 51, 52). The mark (`MenuBarSessionMark`), then two lines, shared with
/// the sessions board:
/// - `MenuBarSessionNameLine`: the name (13 medium, `Label`), the state chip (`MenuBarStateChip`) and, at the end, the
///   time of the last activity;
/// - `MenuBarSessionContextLine`: the context bar and "62% · 124k/200k" when known, the model's short name (else the
///   agent's) and the activity ("Waiting: permission", "Running Bash"), 11, `SecondaryLabel`; at the end, under the
///   time, the project's branch (`AccentText`) only when `branch` is given: a group without a header
///   (`MenuBarSessionGroup.rowBranch`). Otherwise the group's header shows it. The branch yields to the line's text
///   (`MenuBarBranchLineLayout`).
/// The whole row is one button (`MenuBarItemButtonStyle`: hover plate, also for the keyboard's focus; no tooltip);
/// VoiceOver reads `MenuBarRowAccessibility`.
struct MenuBarSessionRowView: View {
    let row: MenuBarSessionRow
    /// The branch for line 2 (`MenuBarSessionGroup.rowBranch`); `nil` when the group's header shows it.
    var branch: String?
    let now: ContinuousClock.Instant
    /// The row has the keyboard's focus (↑↓ in the list): it shows the hover plate and the ring.
    var isFocused = false
    let onOpen: () -> Void
    @Environment(\.uiScale) private var scale
    @Environment(\.locale) private var locale

    var body: some View {
        let bundle = LocalizedBundle.bundle(for: locale)
        Button(action: onOpen) {
            HStack(spacing: scale.length(Layout.menuBarMarkGap)) {
                MenuBarSessionMark(state: row.state, agent: row.agent)
                VStack(alignment: .leading, spacing: scale.length(Layout.menuBarRowLineGap)) {
                    MenuBarSessionNameLine(row: row, now: now)
                    MenuBarSessionContextLine(row: row, branch: branch)
                }
            }
            .padding(.horizontal, scale.length(Layout.popupRowContentInset))
            .frame(height: scale.length(Layout.menuBarRowHeight))
        }
        .buttonStyle(MenuBarItemButtonStyle(isFocused: isFocused))
        .focusable(false) // The list focuses the row around it: one Tab stop, not two.
        .accessibilityLabel(Text(verbatim: MenuBarRowAccessibility.label(
            of: row, now: now, bundle: bundle, locale: locale
        )))
    }
}
