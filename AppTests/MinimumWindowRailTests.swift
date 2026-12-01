import AppKit
import CoreKit
@testable import Kite
import Testing

/// With the project rail at the minimum window: the sidebar keeps its own minimum next to the rail (the main column
/// starts after both), its stored width does not include the rail, and the main column's tab strip is still fully in
/// the window. (`MinimumWindowLayoutTests` runs its banner checks with the rail too: `MinimumWindowHarness`.)
@MainActor
struct MinimumWindowRailTests {
    private static let tolerance: CGFloat = 1

    @Test(arguments: SidebarTextSize.allCases)
    func sidebarKeepsItsMinimumNextToTheRail(textSize: SidebarTextSize) async throws {
        let harness = try await MinimumWindowHarness.make(textSize: textSize, bottomPanelHeight: nil)
        await harness.workspace.select(MinimumWindowHarness.swiftFile).value
        let shown = await Poll.until {
            harness.window.layoutIfNeeded()
            return harness.tabStripFrame() != nil
        }
        #expect(shown)
        let strip = try #require(harness.tabStripFrame())
        let bounds = harness.contentBounds
        let sidebarColumn = Double(Layout.projectRailCollapsedWidth(at: .medium)) + Layout.sidebarMinWidth
        #expect(strip.minX >= sidebarColumn - Self.tolerance, "tab strip at \(strip.minX)")
        #expect(strip.maxX <= bounds.maxX + Self.tolerance)
        #expect(harness.rail.rail.items.count == 6)
        // The stored sidebar width stays the sidebar's own (the rail is not counted in it).
        #expect(abs(harness.workspace.layout.sidebarWidth - Layout.sidebarDefaultWidth) <= Self.tolerance)
        await harness.close()
    }
}
