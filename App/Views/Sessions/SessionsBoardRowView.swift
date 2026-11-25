import SwiftUI

/// One agent tab of the sessions board's card (G3): the menu bar row's mark (`MenuBarSessionMark`), then three lines:
/// the menu bar row's two (`MenuBarSessionNameLine`: name, state chip, time; `MenuBarSessionContextLine`: context bar,
/// "62% · 124k/200k · Opus 5.5 · Waiting: permission") and the project with its branch (`SessionsBoardPlaceLine`);
/// then, in a fixed trailing column centred on the row, the Review button, always visible. A column of its own keeps
/// Review the same distance from every row's text and reads as the row's action, not as a part of one line.
///
/// The row is one button (open: the tab, focused; `MenuBarItemButtonStyle`'s hover plate), on the raised selection
/// chip while it is the keyboard's row (`SelectionBackgroundView`, `.unfocused`: `PressedFill` with a `PanelStroke`
/// edge; the row keeps its own colours, so its state chips, bars and branch read on it, which white-on-`SelectionFill`
/// would not allow without recolouring every shared piece); Review is a second button over the column, not inside it
/// (a hidden copy keeps the column's width). VoiceOver reads the row as one label (`MenuBarRowAccessibility`: agent,
/// name, state and reason, time, context, project and branch) with the selected trait, and Review as its own button
/// and as the row's action. Its context menu (and a second named action) is Send to Coordinator… (G9).
struct SessionsBoardRowView: View {
    let row: MenuBarSessionRow
    let now: ContinuousClock.Instant
    /// The keyboard's row (↑↓ in the card): it shows the selection plate.
    var isSelected = false
    let canReview: Bool
    /// The row's context menu: Send to Coordinator… (G9), with its reason while disabled; `nil`: no menu.
    var sendToCoordinator: HubHandoffMenuEntry?
    let onOpen: () -> Void
    let onReview: () -> Void
    @Environment(\.uiScale) private var scale
    @Environment(\.locale) private var locale

    private var bundle: Bundle {
        LocalizedBundle.bundle(for: locale)
    }

    var body: some View {
        ZStack(alignment: .trailing) {
            Button(action: onOpen) {
                content
            }
            .buttonStyle(MenuBarItemButtonStyle())
            .accessibilityLabel(Text(verbatim: MenuBarRowAccessibility.label(
                of: row, now: now, bundle: bundle, locale: locale
            )))
            .accessibilityAddTraits(isSelected ? .isSelected : [])
            .accessibilityAction(named: Text(verbatim: SessionsBoardText.review(bundle: bundle, locale: locale))) {
                if canReview {
                    onReview()
                }
            }
            .contextMenu {
                if let sendToCoordinator {
                    HubHandoffMenuItems(entry: sendToCoordinator)
                }
            }
            .modifier(SendToCoordinatorAction(entry: sendToCoordinator))
            review
                .padding(.trailing, scale.length(Layout.popupRowContentInset))
        }
        .background {
            SelectionBackgroundView(style: isSelected ? .unfocused : .none)
        }
    }

    private var content: some View {
        HStack(alignment: .center, spacing: scale.length(Layout.sessionsBoardReviewGap)) {
            HStack(alignment: .top, spacing: scale.length(Layout.menuBarMarkGap)) {
                MenuBarSessionMark(state: row.state, agent: row.agent)
                VStack(alignment: .leading, spacing: scale.length(Layout.menuBarRowLineGap)) {
                    MenuBarSessionNameLine(row: row, now: now)
                    MenuBarSessionContextLine(row: row)
                    SessionsBoardPlaceLine(projectName: row.projectName, branch: row.branch)
                }
            }
            review
                .hidden()
                .accessibilityHidden(true)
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
