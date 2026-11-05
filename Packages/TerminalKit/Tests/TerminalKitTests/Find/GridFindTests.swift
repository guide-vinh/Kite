import AppKit
import TerminalCore
@testable import TerminalKit
import Testing

/// The find bar on the real view (brief T12 B test 4, TE-IN-12): show focuses the field; a query finds matches after
/// the off-main search (awaited); next/previous wrap and scroll the viewport; the case toggle; Escape closes and gives
/// focus back; the highlights follow the matches and go when the bar closes.
@MainActor
struct GridFindTests {
    static let text = "alpha needle one\r\nbeta\r\nNeedle two NEEDLE\r\n"

    private static func driver(_ text: String = text) throws -> FindTestDriver {
        let harness = try GridMouseHarness()
        harness.feed(text)
        return FindTestDriver(harness: harness)
    }

    @Test func showOpensTheBarAndFocusesTheField() throws {
        let driver = try Self.driver()
        driver.perform(.showFindInterface)
        let controller = try driver.controller()
        #expect(controller.isShown)
        #expect(controller.bar.superview === driver.view)
        #expect(controller.bar.isEditingQuery)
        #expect(controller.bar.frame.maxX <= driver.view.bounds.maxX)
    }

    @Test func queryFindsMatchesAndHighlightsThem() async throws {
        let driver = try Self.driver()
        driver.perform(.showFindInterface)
        try await driver.search("needle")
        #expect(try driver.matchCount() == 3)
        #expect(try driver.currentIndex() == 0)
        let bar = try driver.bar()
        #expect(bar.matchLabel.stringValue == TerminalFindStrings.position(current: 1, total: 3, isTruncated: false))
        let overlay = try #require(driver.view.overlayDrawState)
        #expect(overlay.currentMatch.count == 1)
        #expect(overlay.findMatches.count == 2)
        let first = try #require(overlay.currentMatch.first)
        #expect(first.lowerBound.column == 6 && first.upperBound.column == 12)
    }

    @Test func noMatchShowsNoResults() async throws {
        let driver = try Self.driver()
        driver.perform(.showFindInterface)
        try await driver.search("missing")
        #expect(try driver.matchCount() == 0)
        #expect(try driver.bar().matchLabel.stringValue == TerminalFindStrings.noResults)
        #expect(driver.view.overlayDrawState == nil)
    }

    @Test func nextAndPreviousWrapAround() async throws {
        let driver = try Self.driver()
        driver.perform(.showFindInterface)
        try await driver.search("needle")
        driver.perform(.nextMatch)
        #expect(try driver.currentIndex() == 1)
        driver.perform(.nextMatch)
        #expect(try driver.currentIndex() == 2)
        driver.perform(.nextMatch)
        #expect(try driver.currentIndex() == 0)
        driver.perform(.previousMatch)
        #expect(try driver.currentIndex() == 2)
        #expect(
            try driver.bar().matchLabel.stringValue
                == TerminalFindStrings.position(current: 3, total: 3, isTruncated: false)
        )
    }

    @Test func returnAndShiftReturnStepAndEscapeCloses() async throws {
        let driver = try Self.driver()
        driver.perform(.showFindInterface)
        try await driver.search("needle")
        let bar = try driver.bar()
        #expect(bar.handle(command: #selector(NSResponder.insertNewline(_:)), shiftHeld: false))
        #expect(try driver.currentIndex() == 1)
        #expect(bar.handle(command: #selector(NSResponder.insertNewline(_:)), shiftHeld: true))
        #expect(try driver.currentIndex() == 0)
        #expect(bar.handle(command: #selector(NSResponder.cancelOperation(_:)), shiftHeld: false))
        let controller = try driver.controller()
        #expect(!controller.isShown)
        #expect(bar.superview == nil)
        #expect(driver.harness.window.firstResponder === driver.view)
        #expect(driver.view.overlayDrawState == nil)
        #expect(!bar.handle(command: #selector(NSResponder.moveLeft(_:)), shiftHeld: false))
    }

    @Test func caseToggleSearchesAgain() async throws {
        let driver = try Self.driver()
        driver.perform(.showFindInterface)
        try await driver.search("needle")
        #expect(try driver.matchCount() == 3)
        let bar = try driver.bar()
        bar.caseButton.performClick(nil)
        #expect(bar.isCaseSensitive)
        await driver.settle()
        #expect(try driver.matchCount() == 1)
        bar.caseButton.performClick(nil)
        await driver.settle()
        #expect(try driver.matchCount() == 3)
    }

    @Test func steppingScrollsTheViewportToTheMatch() async throws {
        let driver = try Self.driver("needle at the top\r\n")
        driver.harness.feedLines(60)
        driver.harness.feed("needle at the bottom")
        driver.perform(.showFindInterface)
        try await driver.search("needle")
        let view = driver.view
        #expect(try driver.matchCount() == 2)
        // The first result picks the match at or below the view's top: the one on the screen.
        #expect(try driver.currentIndex() == 1)
        #expect(view.viewport.isAtBottom)
        driver.perform(.nextMatch)
        #expect(try driver.currentIndex() == 0)
        #expect(!view.viewport.isAtBottom)
        #expect(view.viewport.topLine <= 0 && view.viewport.topLine + view.drawnRows.count > 0)
        driver.perform(.nextMatch)
        let line = try #require(driver.controller().currentMatch?.start.line)
        #expect(view.viewport.topLine <= line && line < view.viewport.topLine + view.drawnRows.count)
    }

    @Test func closingClearsHighlightsAndReopeningSelectsTheQuery() async throws {
        let driver = try Self.driver()
        driver.perform(.showFindInterface)
        try await driver.search("needle")
        driver.perform(.hideFindInterface)
        #expect(driver.view.overlayDrawState == nil)
        #expect(try driver.matchCount() == 0)
        #expect(driver.harness.window.firstResponder === driver.view)
        driver.perform(.showFindInterface)
        await driver.settle()
        #expect(try driver.matchCount() == 3)
        let editor = try #require(driver.bar().searchField.currentEditor())
        #expect(editor.selectedRange == NSRange(location: 0, length: 6))
    }
}
