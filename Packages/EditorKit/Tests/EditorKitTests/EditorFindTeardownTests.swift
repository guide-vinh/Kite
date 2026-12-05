import AppKit
@testable import EditorKit
import Testing

/// Closing an editor while its find bar is open must not wait for the bar's background search (brief 32): with no
/// free dispatch worker the search never runs, and `removeLayoutManager` waited for it on the main thread forever.
/// The bar searches for the system find string, so the test puts the old one back.
@MainActor
@Suite(.findPasteboard)
struct EditorFindTeardownTests {
    /// When the jam lets go on its own: a close that waits for the search ends then, and fails the limit below.
    private static let jamTimeout: TimeInterval = 4
    private static let closeLimit: TimeInterval = 1
    private static let fillDeadline: Duration = .seconds(5)
    private static let barOpening: Duration = .milliseconds(300)

    @Test func closingWithTheFindBarOpenDoesNotWaitForItsSearch() async throws {
        let pasteboard = NSPasteboard(name: .find)
        let saved = pasteboard.string(forType: .string)
        defer {
            pasteboard.clearContents()
            pasteboard.setString(saved ?? "", forType: .string)
        }
        pasteboard.clearContents()
        pasteboard.setString("let", forType: .string)
        let harness = EditorHarness(text: String(repeating: "let a = 1\n", count: 100))
        TestWindowScreen.orderFront(harness.window)
        harness.window.makeFirstResponder(harness.textView)
        let jam = WorkerPoolJam(timeout: Self.jamTimeout)
        defer { jam.release() }
        try #require(await isFilled(jam), "no free dispatch worker is left")
        let show = NSMenuItem()
        show.tag = NSTextFinder.Action.showFindInterface.rawValue
        harness.textView.performTextFinderAction(show)
        try await Task.sleep(for: Self.barOpening)
        try #require(harness.controller.scrollView.isFindBarVisible)

        let start = Date()
        harness.close()

        #expect(Date().timeIntervalSince(start) < Self.closeLimit)
    }

    private func isFilled(_ jam: WorkerPoolJam) async -> Bool {
        let clock = ContinuousClock()
        let deadline = clock.now + Self.fillDeadline
        while clock.now < deadline {
            if jam.isFull() {
                return true
            }
            await Task.yield()
        }
        return false
    }
}
