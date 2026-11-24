import SwiftUI

/// The sessions board's card over a project window (G3, DECISIONS 2026-11-25 "overlay card"), in the Quick Open card
/// (`QuickOpenCard`: its scrim, placement and appear animation): the title row, the rows (`SessionsBoardList`, as
/// tall as the window leaves room for, then scrolling), the reason the selected row cannot be reviewed (visible text,
/// never a tooltip), and the footer with every key the card takes (`PopupFooterHint.sessionsBoardFooter`).
///
/// **Keyboard:** the card takes it when it opens (the user opened it) and gives it back when it closes
/// (`FocusRestoringAnchor`): ↑/↓ select, ↩ opens the selected row (its tab, focused), ⌘↩ reviews it, Esc closes. The
/// board updating (a state change, a new session) changes rows, never the focus.
struct SessionsBoardOverlay: View {
    let board: SessionsBoardViewModel
    let card: SessionsBoardCardViewModel
    /// ↩ alone opens the selected row.
    private static let plainReturn = Shortcut(key: KeyEquivalent.return.character, modifiers: [])
    @FocusState private var isFocused: Bool
    @Environment(\.uiScale) private var scale
    @Environment(\.palette) private var palette
    @Environment(\.locale) private var locale

    private var bundle: Bundle {
        LocalizedBundle.bundle(for: locale)
    }

    var body: some View {
        let rows = board.rows
        let selected = card.selectedRow(in: rows)
        let reason = selected.flatMap(board.reviewUnavailableReason)
        QuickOpenCard(
            accessibilityLabel: SessionsBoardText.title(bundle: bundle, locale: locale),
            footer: PopupFooterHint.sessionsBoardFooter(hasRow: selected != nil, canReview: reason == nil),
            dismiss: card.dismiss
        ) {
            VStack(spacing: 0) {
                title
                hairline
                SessionsBoardList(board: board, card: card, fixedHeight: fixedHeight(hasNote: reason != nil))
                if let reason {
                    note(reason)
                }
            }
            .focusable()
            .focusEffectDisabled()
            .focused($isFocused)
            .onAppear { isFocused = true }
            .onKeyPress(.upArrow) { card.move(.up, in: board.rows) ? .handled : .ignored }
            .onKeyPress(.downArrow) { card.move(.down, in: board.rows) ? .handled : .ignored }
            .onKeyPress(keys: [.return], action: returnPressed)
            .onKeyPress(.escape) {
                card.dismiss()
                return .handled
            }
        }
        .background {
            FocusRestoringAnchor { restore in
                card.restoreFocus = restore
            }
        }
    }

    /// ↩ opens the selected row; ⌘↩ reviews it (`ShortcutRegistry.sessionsBoardReview`).
    private func returnPressed(_ press: KeyPress) -> KeyPress.Result {
        if ShortcutRegistry.sessionsBoardReview.matches(key: press.key, modifiers: press.modifiers) {
            return card.reviewSelected(board: board) ? .handled : .ignored
        }
        guard Self.plainReturn.matches(key: press.key, modifiers: press.modifiers) else {
            return .ignored
        }
        return card.openSelected(board: board) ? .handled : .ignored
    }

    /// The card's parts around the list: the title, the note when it shows, the footer and their hairlines.
    private func fixedHeight(hasNote: Bool) -> CGFloat {
        scale.length(Layout.sessionsBoardTitleHeight) + scale.length(Layout.popupFooterHeight)
            + 2 * Layout.hairlineWidth + (hasNote ? scale.length(Layout.sessionsBoardNoteHeight) : 0)
    }

    private var title: some View {
        Text(verbatim: SessionsBoardText.title(bundle: bundle, locale: locale))
            .uiFont(Typography.sessionsBoardTitle)
            .foregroundStyle(palette.label)
            .lineLimit(1)
            .padding(.horizontal, scale.length(Layout.popupRowContentInset))
            .frame(maxWidth: .infinity, minHeight: scale.length(Layout.sessionsBoardTitleHeight), alignment: .leading)
            .accessibilityAddTraits(.isHeader)
    }

    private var hairline: some View {
        Rectangle()
            .fill(palette.separator)
            .frame(height: Layout.hairlineWidth)
            .accessibilityHidden(true)
    }

    /// "Can’t review: Not a git repository", for the selected row.
    private func note(_ reason: SessionChangesUnavailableReason) -> some View {
        Text(verbatim: SessionsBoardText.cannotReview(reason, bundle: bundle, locale: locale))
            .uiFont(Typography.sessionsBoardEmpty)
            .foregroundStyle(palette.secondaryLabel)
            .lineLimit(1)
            .truncationMode(.tail)
            .padding(.horizontal, scale.length(Layout.popupRowContentInset))
            .frame(maxWidth: .infinity, minHeight: scale.length(Layout.sessionsBoardNoteHeight), alignment: .leading)
    }
}
