import AppKit
@testable import Kite
import SwiftUI
import Testing

/// The contrast guard carries the card's colours; the list shrinks to the room left in a small window at every text
/// size; the rail's glyphs do not change; the window reports its project activated.
@MainActor
struct ProjectSwitcherLayoutTests {
    @Test(arguments: ContrastScope.all)
    func everyPairMeetsItsThreshold(scope: ContrastScope) throws {
        #expect(ProjectSwitcherContrastPairs.all.count == 6)
        let guarded = Set(UIContrastPairs.all.map(\.name))
        for pair in ProjectSwitcherContrastPairs.all {
            #expect(guarded.contains(pair.name))
            let ratio = try pair.ratio(in: scope)
            #expect(ratio >= pair.threshold, "\(pair.name) [\(scope)]: \(ratio) < \(pair.threshold)")
        }
    }

    @Test func aRoomyWindowGetsQuickOpensBudget() {
        #expect(ProjectSwitcherGeometry.listMaxHeight(contentHeight: 900, scale: .medium) == 376)
    }

    /// 80 (top inset) + 16 (bottom margin) + 50 + 34 + 2 of chrome.
    @Test func theMinimumWindowShrinksTheList() {
        #expect(ProjectSwitcherGeometry.listMaxHeight(contentHeight: 380, scale: .medium) == 198)
    }

    @Test(arguments: UITextSize.allCases)
    func theCardAlwaysFitsTheMinimumWindow(size: UITextSize) {
        let scale = size.scale
        let content = scale.length(Layout.windowMinHeight) - Layout.titlebarRowHeight
        let list = ProjectSwitcherGeometry.listMaxHeight(contentHeight: content, scale: scale)
        let card = scale.length(Layout.quickOpenFieldHeight) + list + scale.length(Layout.popupFooterHeight)
            + 2 * Layout.hairlineWidth
        #expect(list > 0)
        #expect(Layout.quickOpenTopInset + card < content)
    }

    @Test func aTinyHeightNeverGoesNegative() {
        #expect(ProjectSwitcherGeometry.listMaxHeight(contentHeight: 10, scale: .medium) == 0)
    }

    /// In the real window at the minimum size, with more rows than fit: the field stays inside (the footer: renders
    /// `switcher-min-*` and the geometry tests above; it has no AppKit view to read a frame from).
    @Test(arguments: [UITextSize.medium, .extraLarge])
    func theFieldStaysInsideTheMinimumWindow(size: UITextSize) async throws {
        let scale = size.scale
        let rendered = try await ProjectSwitcherRender.window(
            size: NSSize(
                width: scale.length(Layout.windowMinWidth), height: scale.length(Layout.windowMinHeight)
            ),
            textSize: size, appearance: .aqua, theme: .kiteSky
        )
        rendered.present()
        let field = await rendered.field()
        let frame = try #require(field).convert(try #require(field).bounds, to: nil)
        let window = rendered.window
        #expect(frame.minY > 0)
        #expect(frame.maxY < window.frame.height)
        await rendered.close()
    }

    @Test func theObserverReportsTheWindowBecomingKey() {
        var calls = 0
        let view = ProjectWindowObserverView()
        let window = NSWindow(contentRect: .zero, styleMask: .titled, backing: .buffered, defer: true)
        window.isReleasedWhenClosed = false
        defer { window.close() }
        window.contentView?.addSubview(view)
        view.onBecameKey = { calls += 1 }
        #expect(calls == 0, "the window is not key yet")
        NotificationCenter.default.post(name: NSWindow.didBecomeKeyNotification, object: window)
        #expect(calls == 1)
        view.removeFromSuperview()
        NotificationCenter.default.post(name: NSWindow.didBecomeKeyNotification, object: window)
        #expect(calls == 1, "a view that left the window stops listening")
    }

    @Test func theObserverReportsAWindowThatIsAlreadyKey() {
        var calls = 0
        let view = ProjectWindowObserverView()
        let window = KeyAppearanceWindow(contentRect: .zero, styleMask: .titled, backing: .buffered, defer: true)
        window.isReleasedWhenClosed = false
        defer { window.close() }
        window.contentView?.addSubview(view)
        view.onBecameKey = { calls += 1 }
        #expect(calls == 1, "the project became known while its window was key")
        view.onBecameKey = { calls += 1 }
        #expect(calls == 1, "a replaced closure (each SwiftUI update) reports nothing")
    }
}
