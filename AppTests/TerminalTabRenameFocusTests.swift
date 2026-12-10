@testable import Kite
import Testing

/// The rename field's focus story (`TerminalTabRenameFocus`, FR-TERM-17): a focus loss commits only after the field
/// had the keyboard, and the field ends once.
struct TerminalTabRenameFocusTests {
    /// Run 48535178717 t05: the field was told it lost the keyboard before it ever had it; it must stay open.
    @Test func aFocusLossBeforeTheFieldHadTheKeyboardDoesNothing() {
        var focus = TerminalTabRenameFocus()
        #expect(focus.loseFocus() == nil)
        #expect(!focus.hadFocus)
        #expect(!focus.isFinished)
        focus.gainFocus()
        #expect(focus.submit() == .commit) // Still open: Return then commits.
    }

    @Test func aFocusLossAfterTheFieldHadTheKeyboardCommits() {
        var focus = TerminalTabRenameFocus()
        focus.gainFocus()
        #expect(focus.hadFocus)
        #expect(focus.loseFocus() == .commit)
        #expect(focus.isFinished)
    }

    @Test func returnCommitsAndEscapeCancels() {
        var submitted = TerminalTabRenameFocus()
        submitted.gainFocus()
        #expect(submitted.submit() == .commit)
        var cancelled = TerminalTabRenameFocus()
        cancelled.gainFocus()
        #expect(cancelled.cancel() == .cancel)
    }

    /// Return or Escape removes the field, which then loses the keyboard: that loss must not commit again.
    @Test func theFieldEndsOnce() {
        var focus = TerminalTabRenameFocus()
        focus.gainFocus()
        #expect(focus.cancel() == .cancel)
        #expect(focus.loseFocus() == nil)
        #expect(focus.submit() == nil)
        #expect(focus.cancel() == nil)
        var committed = TerminalTabRenameFocus()
        committed.gainFocus()
        #expect(committed.submit() == .commit)
        #expect(committed.loseFocus() == nil)
    }

    /// The keyboard coming back after a focus loss that did nothing (it never had it) makes a later loss commit.
    @Test func aLateFocusStillCommitsOnTheNextLoss() {
        var focus = TerminalTabRenameFocus()
        #expect(focus.loseFocus() == nil)
        focus.gainFocus()
        #expect(focus.loseFocus() == .commit)
    }
}
