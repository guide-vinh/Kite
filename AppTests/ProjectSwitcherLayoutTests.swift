import AppKit
@testable import Kite
import SwiftUI
import Testing

/// The contrast guard carries the card's colours (the selected avatar's ring and the missing name included); the card
/// fits a small window at every text size (the family's geometry: `PopupGeometryTests`, `PopupCardMinimumWindowTests`);
/// the rail's glyphs do not change; the window reports its project activated.
@MainActor
struct ProjectSwitcherLayoutTests {
    @Test(arguments: ContrastScope.all)
    func everyPairMeetsItsThreshold(scope: ContrastScope) throws {
        #expect(ProjectSwitcherContrastPairs.all.count == 2 + ProjectAvatarColor.allCases.count + 5)
        let guarded = Set(UIContrastPairs.all.map(\.name))
        for pair in ProjectSwitcherContrastPairs.all {
            #expect(guarded.contains(pair.name))
            let ratio = try pair.ratio(in: scope)
            #expect(ratio >= pair.threshold, "\(pair.name) [\(scope)]: \(ratio) < \(pair.threshold)")
        }
    }

    /// Spec §2 (fix round 1): the selected row's 1 pt `OnSelection` ring is white against the plate and against every
    /// avatar fill; the missing row's name is `SecondaryLabel` on the card. Each is a pair of the guard above, so it
    /// is measured for every theme and mode.
    @Test func theRingAndTheMissingNameAreInTheGuard() {
        let guarded = Set(UIContrastPairs.all.map(\.name))
        let onPlate = "Project switcher selected row glyphs (white on SelectionFill)"
        #expect(guarded.contains(onPlate), "the ring on the plate")
        for avatar in ProjectAvatarColor.allCases {
            let onAvatar = "Project switcher selected avatar ring (white on the \(avatar) avatar)"
            #expect(guarded.contains(onAvatar))
        }
        #expect(guarded.contains("Project switcher missing folder's name (secondary on the card)"))
    }

    /// In the real window at the minimum size, with more rows than fit: the field stays inside, and the card keeps the
    /// family's side margin (the footer: renders `switcher-min-*` and `PopupGeometryTests`; it has no AppKit view to
    /// read a frame from).
    @Test(.tags(.rendering), .runsRendering, arguments: [UITextSize.medium, .extraLarge])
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
        #expect(frame.minX >= Layout.popupHorizontalWindowMargin)
        #expect(frame.maxX <= window.frame.width - Layout.popupHorizontalWindowMargin)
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
