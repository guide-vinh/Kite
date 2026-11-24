import SwiftUI

/// One agent tab of the sessions board (G3), in both forms: the menu bar row's mark (`MenuBarSessionMark`), then three
/// lines: the menu bar row's two (`MenuBarSessionNameLine`: name, state chip, time; `MenuBarSessionContextLine`:
/// context bar, "62% · 124k/200k · Opus 5.5 · Waiting: permission") and the project with its branch
/// (`SessionsBoardPlaceLine`), with a Review button, always visible, at that line's end.
///
/// The row is one button (open: the tab, focused; `MenuBarItemButtonStyle`'s hover and focus plates); Review is a
/// second button over its trailing corner, not inside it (a hidden copy keeps its room on line 3). VoiceOver reads the
/// row as one label (`MenuBarRowAccessibility`, which says the project and branch) and Review as its own button.
struct SessionsBoardRowView: View {
    let row: MenuBarSessionRow
    let now: ContinuousClock.Instant
    /// The row has the keyboard's focus (↑↓ in the list): it shows the hover plate.
    var isFocused = false
    let canReview: Bool
    let onOpen: () -> Void
    let onReview: () -> Void
    @Environment(\.uiScale) private var scale
    @Environment(\.locale) private var locale

    private var bundle: Bundle {
        LocalizedBundle.bundle(for: locale)
    }

    var body: some View {
        ZStack(alignment: .bottomTrailing) {
            Button(action: onOpen) {
                content
            }
            .buttonStyle(MenuBarItemButtonStyle(isFocused: isFocused))
            .accessibilityLabel(Text(verbatim: MenuBarRowAccessibility.label(
                of: row, now: now, bundle: bundle, locale: locale
            )))
            review
                .padding(.trailing, scale.length(Layout.popupRowContentInset))
                .padding(.bottom, scale.length(Layout.sessionsBoardRowVerticalPadding))
        }
    }

    private var content: some View {
        HStack(alignment: .top, spacing: scale.length(Layout.menuBarMarkGap)) {
            MenuBarSessionMark(state: row.state, agent: row.agent)
            VStack(alignment: .leading, spacing: scale.length(Layout.menuBarRowLineGap)) {
                MenuBarSessionNameLine(row: row, now: now)
                MenuBarSessionContextLine(row: row)
                HStack(spacing: scale.length(Layout.menuBarRowItemGap)) {
                    SessionsBoardPlaceLine(projectName: row.projectName, branch: row.branch)
                    review
                        .hidden()
                        .accessibilityHidden(true)
                }
            }
        }
        .padding(.horizontal, scale.length(Layout.popupRowContentInset))
        .padding(.vertical, scale.length(Layout.sessionsBoardRowVerticalPadding))
    }

    private var review: some View {
        Button(SessionsBoardText.review(bundle: bundle, locale: locale), action: onReview)
            .buttonStyle(SessionsBoardReviewButtonStyle())
            .disabled(!canReview)
            .accessibilityLabel(Text(verbatim: SessionsBoardText.reviewAccessibility(
                of: row.name, bundle: bundle, locale: locale
            )))
    }
}
