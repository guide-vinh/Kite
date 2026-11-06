import AppKit
@testable import Kite
import Testing

/// The toolbar's title view must not cover the main column's top row (brief 21 fix round 2). macOS 15+ removes it
/// through SwiftUI (`.toolbar(removing: .title)`); macOS 14 (the minimum) has no such API and relies on
/// `WindowChromeView` keeping `titleVisibility` hidden (SwiftUI sets it back to visible when the navigation title
/// changes, as opening the file here does). Both branches run, the macOS 14 one forced through
/// `\.toolbarTitleRemoval`: the window's real hit test along the whole row (frame view, title-bar area included)
/// reaches Kite's content (the tab, the window-drag view at empty strip space), never a title-bar view, also after
/// the title changes and after something makes it visible again.
@MainActor
struct ToolbarTitleRemovalTests {
    /// Distance between the sampled points along the row.
    private static let sampleStep: CGFloat = 40

    @Test(arguments: [ToolbarTitleRemoval.swiftUI, .appKit])
    func theTopRowIsHitAsKiteContent(removal: ToolbarTitleRemoval) async throws {
        let harness = try await TopRowHarness.make(opensFile: true, titleRemoval: removal)
        let window = harness.window
        #expect(window.title == "WordCounter.swift — Kite") // The title itself stays set.
        #expect(window.titleVisibility == .hidden)
        try expectRowHitsContent(harness)
        window.title = "Other.swift — Kite"
        window.titleVisibility = .visible // What SwiftUI does on a navigation title change.
        #expect(await Poll.until { window.titleVisibility == .hidden })
        window.layoutIfNeeded()
        try await Task.sleep(for: SnapshotRenderer.settleTime)
        try expectRowHitsContent(harness)
        await harness.close()
    }

    /// The tab and the empty strip space are hit as Kite's views, and every sampled point of the row from the main
    /// column's left edge to the window's right edge hits a view inside the content view.
    private func expectRowHitsContent(_ harness: TopRowHarness) throws {
        let window = harness.window
        let contentView = try #require(window.contentView)
        let editor = try harness.editorFrame()
        let drag = try #require(harness.dragViews().first)
        let tabHit = try #require(harness
            .hit(at: harness.topRowPoint(x: editor.minX + Layout.editorTabMinWidth.base / 2)))
        #expect(!(tabHit is WindowDragView))
        #expect(tabHit.isDescendant(of: contentView))
        #expect(try harness.hit(at: harness.topRowPoint(x: drag.frame.midX)) === drag.view)
        for x in stride(from: editor.minX + 1, to: window.frame.width - 1, by: Self.sampleStep) {
            let hit = try harness.hit(at: harness.topRowPoint(x: x))
            #expect(hit?.isDescendant(of: contentView) == true, "x = \(x): \(String(describing: hit))")
        }
    }
}
