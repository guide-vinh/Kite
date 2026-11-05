import AppKit
import TerminalCore
@testable import TerminalKit
import Testing

/// The find bar's search life cycle (brief T12 B test 4, TE-IN-12): the cap label, a new query cancelling the old
/// search, new output searching again near the same match, the menu actions through the field editor, validation and
/// "Use Selection for Find".
@MainActor
struct GridFindSearchTests {
    private static func driver(_ text: String = GridFindTests.text) throws -> FindTestDriver {
        let harness = try GridMouseHarness()
        harness.feed(text)
        return FindTestDriver(harness: harness)
    }

    @Test func capShowsTheTruncatedCount() async throws {
        let row = String(repeating: "a ", count: 40)
        let driver = try Self.driver(String(repeating: row + "\r\n", count: 300))
        driver.perform(.showFindInterface)
        try await driver.search("a")
        let controller = try driver.controller()
        #expect(controller.result.isTruncated)
        #expect(controller.result.matches.count == TerminalLimits.maxFindMatches)
        let label = controller.bar.matchLabel.stringValue
        #expect(label.contains(TerminalLimits.maxFindMatches.formatted(.number) + "+"))
    }

    @Test func aNewQueryCancelsTheOldSearch() async throws {
        let driver = try Self.driver()
        driver.perform(.showFindInterface)
        let bar = try driver.bar()
        let controller = try driver.controller()
        bar.searchField.stringValue = "needle"
        bar.controlTextDidChange(Notification(name: NSControl.textDidChangeNotification, object: bar.searchField))
        let first = try #require(controller.searchTask)
        bar.searchField.stringValue = "beta"
        bar.controlTextDidChange(Notification(name: NSControl.textDidChangeNotification, object: bar.searchField))
        #expect(first.isCancelled)
        await first.value
        await driver.settle()
        #expect(controller.query == "beta")
        #expect(controller.result.matches.count == 1)
        #expect(controller.result.matches.first?.start.column == 0)
    }

    @Test func newOutputSearchesAgainAndKeepsTheCurrentMatch() async throws {
        let driver = try Self.driver()
        driver.perform(.showFindInterface)
        try await driver.search("needle")
        driver.perform(.nextMatch)
        let before = try #require(driver.controller().currentMatch)
        driver.harness.feed("one more needle\r\n")
        await driver.settle()
        #expect(try driver.matchCount() == 4)
        #expect(try driver.controller().currentMatch == before)
    }

    @Test func findNextFromTheFocusedFieldReachesTheView() async throws {
        let driver = try Self.driver()
        driver.perform(.showFindInterface)
        try await driver.search("needle")
        let responder = try #require(driver.harness.window.firstResponder)
        #expect(responder !== driver.view)
        // The App's `TextFinderCommand` path: the first responder (the field editor) gets the action.
        let handled = responder.tryToPerform(
            #selector(NSResponder.performTextFinderAction(_:)), with: FindTestDriver.sender(.nextMatch)
        )
        #expect(handled)
        #expect(try driver.currentIndex() == 1)
    }

    /// T12w A: the focused field's editor validates text-finder actions as the view does (an `NSTextView` would
    /// refuse them), so the App's find items stay usable while the user types.
    @Test func focusedFieldValidatesFindActionsLikeTheView() async throws {
        let driver = try Self.driver()
        driver.perform(.showFindInterface)
        let editor = try #require(driver.harness.window.firstResponder as? NSTextView)
        func enabled(_ action: NSTextFinder.Action) -> Bool {
            let item = NSMenuItem(
                title: "", action: #selector(NSResponder.performTextFinderAction(_:)), keyEquivalent: ""
            )
            item.tag = action.rawValue
            return editor.validateUserInterfaceItem(item)
        }
        #expect(enabled(.showFindInterface))
        #expect(!enabled(.nextMatch))
        try await driver.search("needle")
        #expect(enabled(.nextMatch))
        #expect(enabled(.previousMatch))
    }

    @Test func menuValidationFollowsTheState() async throws {
        let driver = try Self.driver()
        let view = driver.view
        func enabled(_ action: NSTextFinder.Action) -> Bool {
            let item = NSMenuItem(
                title: "", action: #selector(NSResponder.performTextFinderAction(_:)), keyEquivalent: ""
            )
            item.tag = action.rawValue
            return view.validateUserInterfaceItem(item)
        }
        #expect(enabled(.showFindInterface))
        #expect(!enabled(.nextMatch))
        #expect(!enabled(.hideFindInterface))
        #expect(!enabled(.setSearchString))
        driver.perform(.showFindInterface)
        try await driver.search("needle")
        #expect(enabled(.nextMatch) && enabled(.previousMatch) && enabled(.hideFindInterface))
    }

    @Test func useSelectionForFindTakesTheSelectedText() async throws {
        let driver = try Self.driver()
        try driver.harness.drag(from: (6.0, 0.5), through: [(12.0, 0.5)])
        #expect(driver.harness.copiedText() == "needle")
        driver.perform(.setSearchString)
        #expect(try driver.controller().query == "needle")
        #expect(try driver.bar().searchField.stringValue == "needle")
        driver.perform(.showFindInterface)
        await driver.settle()
        #expect(try driver.matchCount() == 3)
    }
}
