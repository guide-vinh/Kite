import AppKit
@testable import Kite
import Testing

/// AUDIT3 RN6 follow-up for the Changes list: each section's header is a row whose title and count are one heading
/// with no press, and whose Stage all / Unstage all link is a button of its own. Pressing the heading, as VoiceOver's
/// VO-Space does, hides none of the section's rows (as a List section header it did).
@MainActor
struct ChangesSectionHeaderAccessibilityTests {
    private static let pressSelector = "accessibilityPerformPress"

    @Test func headingsHaveNoPressAndTheLinkIsItsOwnButton() async throws {
        var options = BranchSnapshotWindow.Options(size: .medium, appearance: .aqua)
        options.sidebarTab = .changes
        options.status = .success(GitChangesSample.all)
        let snapshot = try #require(await BranchSnapshotWindow(options))
        LayoutElementCollector.enableAccessibility()
        try await Task.sleep(for: SnapshotRenderer.settleTime)
        let window = snapshot.window
        let list = try #require(FirstClickProbe.view(of: NSOutlineView.self, under: window.contentView) {
            !$0.isHiddenOrHasHiddenAncestor
        })
        let rows = list.numberOfRows
        let elements = AccessibilityNodeWalker.elements(in: window)
        let headings = elements.filter { $0.info.role == "AXHeading" && $0.info.label.hasPrefix("Untracked") }
        let heading = try #require(headings.first, "the Untracked heading")
        #expect(!heading.info.label.contains("Stage all"), "the link is not part of the heading: \(heading.info.label)")
        #expect(elements.contains {
            $0.info.role == NSAccessibility.Role.button.rawValue && $0.info.label == "Stage all"
        })
        if heading.object.responds(to: NSSelectorFromString(Self.pressSelector)) {
            _ = heading.object.perform(NSSelectorFromString(Self.pressSelector))
        }
        try await Task.sleep(for: SnapshotRenderer.settleTime)
        #expect(list.numberOfRows == rows, "pressing the heading hid no row")
        await snapshot.close()
    }
}
