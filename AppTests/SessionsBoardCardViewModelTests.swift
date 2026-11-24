import Foundation
@testable import Kite
import Testing

/// G3: the sessions board card's own state and actions over a board on fakes (`SessionsBoardFixture`): toggle with the
/// first row selected, ↑/↓, a selection whose row left falls back to the first, Esc gives the keyboard back, open
/// closes without giving it back and routes the row, Review only for a row that can be reviewed; the footer's hints.
@MainActor
struct SessionsBoardCardViewModelTests {
    private final class Calls {
        var restores = 0
    }

    private func card() -> (SessionsBoardCardViewModel, SessionsBoardFixture, Calls) {
        let fixture = SessionsBoardFixture()
        let card = SessionsBoardCardViewModel()
        let calls = Calls()
        card.restoreFocus = { calls.restores += 1 }
        return (card, fixture, calls)
    }

    @Test func toggleOpensOnTheFirstRowAndClosesGivingTheKeyboardBack() {
        let (card, fixture, calls) = card()
        let rows = fixture.board.rows
        card.toggle(rows: rows)
        #expect(card.isPresented)
        #expect(card.selection == rows.first?.id)
        card.toggle(rows: rows)
        #expect(!card.isPresented)
        #expect(calls.restores == 1)
        card.dismiss()
        #expect(calls.restores == 1, "a closed card gives nothing back again")
    }

    @Test func arrowsMoveTheSelectionAndStopAtTheEnds() {
        let (card, fixture, _) = card()
        let rows = fixture.board.rows
        card.toggle(rows: rows)
        #expect(card.move(.up, in: rows))
        #expect(card.selection == rows[0].id)
        for _ in rows {
            card.move(.down, in: rows)
        }
        #expect(card.selection == rows.last?.id)
        card.move(.up, in: rows)
        #expect(card.selection == rows[rows.count - 2].id)
        #expect(!card.move(.down, in: []))
    }

    @Test func aSelectionWhoseRowLeftFallsBackToTheFirst() {
        let (card, fixture, _) = card()
        let rows = fixture.board.rows
        card.toggle(rows: rows)
        card.move(.down, in: rows)
        let remaining = Array(rows.dropFirst(2))
        #expect(card.selectedRow(in: remaining)?.id == remaining.first?.id)
        #expect(card.selectedRow(in: []) == nil)
    }

    @Test func openClosesWithoutGivingTheKeyboardBackAndRoutesTheRow() {
        let (card, fixture, calls) = card()
        let rows = fixture.board.rows
        card.toggle(rows: rows)
        card.move(.down, in: rows)
        #expect(card.openSelected(board: fixture.board))
        #expect(!card.isPresented)
        #expect(calls.restores == 0)
        #expect(fixture.opened == [rows[1].target])
    }

    @Test func reviewActsOnlyOnAReviewableRow() throws {
        let (card, fixture, calls) = card()
        let rows = fixture.board.rows
        let blocked = try #require(rows.first { $0.projectURL == SessionsBoardFixture.notes })
        let reviewable = try #require(rows.first)
        card.toggle(rows: rows)
        #expect(!card.review(blocked, board: fixture.board))
        #expect(card.isPresented, "the card stays and shows the reason")
        #expect(card.selection == blocked.id)
        #expect(fixture.reviewed.isEmpty)
        #expect(card.review(reviewable, board: fixture.board))
        #expect(!card.isPresented)
        #expect(calls.restores == 1, "Review gives the keyboard back first")
        #expect(fixture.reviewed == [reviewable.target])
    }

    @Test func footerShowsEveryKeyAndReviewOnlyWhenItActs() {
        #expect(PopupFooterHint.sessionsBoardFooter(hasRow: true, canReview: true).map(\.id) == [
            PopupFooterHint.navigate.id, PopupFooterHint.open.id, PopupFooterHint.reviewSession.id,
            PopupFooterHint.closeCard.id,
        ])
        #expect(PopupFooterHint.sessionsBoardFooter(hasRow: true, canReview: false).map(\.id) == [
            PopupFooterHint.navigate.id, PopupFooterHint.open.id, PopupFooterHint.closeCard.id,
        ])
        #expect(PopupFooterHint.sessionsBoardFooter(hasRow: false, canReview: false).map(\.id) == [
            PopupFooterHint.closeCard.id,
        ])
        #expect(PopupFooterHint.reviewSession.keyCapText() == "⌘↩")
    }

    @Test func theReasonReadsInBothLanguages() throws {
        let english = try LocalizationBundle.bundle(for: "en")
        let vietnamese = try LocalizationBundle.bundle(for: "vi")
        #expect(SessionsBoardText.cannotReview(.notARepository, bundle: english).hasPrefix("Can’t review: "))
        #expect(SessionsBoardText.cannotReview(.notARepository, bundle: vietnamese).hasPrefix("Không xem lại được: "))
    }
}
