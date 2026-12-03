import AppKit
import TerminalCore
@testable import TerminalKit
import Testing

/// The TS renders (brief TS test 5): each engine, Kite Sky light and dark, at rest with scrollback, drawn offscreen
/// at 2× with its subviews. The trailing scroller strip must hold nothing but the terminal background (no visible
/// scrollbar); a control render with the scroller revealed shows that the probe does see a knob. With
/// `KITE_SNAPSHOT_DIR=<dir>` the at-rest PNGs are written as `ts-<swiftterm|grid>-rest-<light|dark>@2x.png` (and
/// the control as `ts-…-shown-…`).
@MainActor
@Suite(.tags(.rendering), .runsRendering)
struct TerminalScrollerSnapshotTests {
    private static func background(_ variant: KiteSkyTheme.Variant) throws -> TerminalRGB {
        try TerminalRenderColors(theme: KiteSkyTheme.theme(variant)).palette.background
    }

    private static func name(_ engine: String, _ variant: KiteSkyTheme.Variant) -> String {
        "ts-\(engine)-rest-\(variant.rawValue)@\(Int(ScrollerTestSupport.scale))x.png"
    }

    @Test(arguments: KiteSkyTheme.Variant.allCases)
    func swiftTermAtRestShowsNoScrollbar(variant: KiteSkyTheme.Variant) throws {
        let hosted = try ScrollerTestSupport.hostedSwiftTerm(variant: variant)
        defer { hosted.window.close() }
        let scroller = hosted.view.overlayScroller
        scroller.preferredStyle = { .overlay }
        hosted.view.feed(text: ScrollerTestSupport.lines(ScrollerTestSupport.scrollbackLines))
        #expect(scroller.metrics.canScroll, "a scroller would be enabled")
        try expectNoScrollbar(
            in: hosted.view, scroller: scroller, exactBackground: nil, name: Self.name("swiftterm", variant)
        )
    }

    @Test(arguments: KiteSkyTheme.Variant.allCases)
    func gridAtRestShowsNoScrollbar(variant: KiteSkyTheme.Variant) throws {
        let harness = try GridMouseHarness(variant: variant)
        let scroller = harness.view.overlayScroller
        scroller.preferredStyle = { .overlay }
        harness.feedLines(ScrollerTestSupport.scrollbackLines)
        #expect(scroller.metrics.canScroll, "a scroller would be enabled")
        try expectNoScrollbar(
            in: harness.view, scroller: scroller, exactBackground: Self.background(variant),
            name: Self.name("grid", variant)
        )
    }

    /// The strip must match the background as drawn in the same image: the pixel just left of the strip on the empty
    /// bottom row (SwiftTerm's colours go through colour management, so its pixels are near, not equal to, the theme
    /// values; the grid draws the theme background exactly, which `exactBackground` checks).
    private func expectNoScrollbar(
        in view: NSView, scroller: TerminalOverlayScroller, exactBackground: TerminalRGB?, name: String
    ) throws {
        let width = ScrollerTestSupport.scrollerWidth
        let rest = try ScrollerTestSupport.cacheDisplay(view)
        try ScrollerTestSupport.write(rest, name: name)
        let stripX = rest.pixelsWide - Int((width * ScrollerTestSupport.scale).rounded(.up))
        let background = ScrollerTestSupport.rgb(rest, x: stripX - 1, y: rest.pixelsHigh - 1)
        if let exactBackground {
            #expect(background == exactBackground, "\(name)")
        }
        let ink = ScrollerTestSupport.inkPixels(in: rest, trailingWidth: width, background: background)
        let first = ink.first.map { "\($0) \(ScrollerTestSupport.rgb(rest, x: $0.x, y: $0.y))" } ?? "-"
        #expect(ink.isEmpty, "\(name): \(ink.count) scrollbar pixels, first \(first) vs \(background)")

        // Control: the same probe sees the knob once the scroller shows (Always style, fade finished).
        scroller.preferredStyle = { .legacy }
        scroller.refresh()
        scroller.alphaValue = 1
        let shown = try ScrollerTestSupport.cacheDisplay(view)
        try ScrollerTestSupport.write(shown, name: name.replacingOccurrences(of: "-rest-", with: "-shown-"))
        let knob = ScrollerTestSupport.inkPixels(in: shown, trailingWidth: width, background: background)
        #expect(!knob.isEmpty, "\(name): the probe sees a revealed scroller")
        // Only the knob is drawn (no track): every pixel that shows lies in the knob's rect (plus one point of
        // antialiasing), which sits at the bottom (the view is at the live bottom).
        let knobRect = devicePixelRect(of: scroller.rect(for: .knob), in: scroller, of: view)
            .insetBy(dx: -ScrollerTestSupport.scale, dy: -ScrollerTestSupport.scale)
        let outside = knob.filter { !knobRect.contains(CGPoint(x: $0.x, y: $0.y)) }
        #expect(outside.isEmpty, "\(name): \(outside.count) track pixels outside the knob \(knobRect)")
        #expect(knobRect.maxY >= CGFloat(shown.pixelsHigh) - ScrollerTestSupport.scale * 4, "\(name): knob at bottom")
    }

    /// `rect` (scroller coordinates) in device pixels of a capture of `view`, y from the top.
    private func devicePixelRect(of rect: NSRect, in scroller: NSView, of view: NSView) -> CGRect {
        var inView = scroller.convert(rect, to: view)
        if !view.isFlipped {
            inView.origin.y = view.bounds.height - inView.maxY
        }
        let scale = ScrollerTestSupport.scale
        return CGRect(
            x: inView.minX * scale, y: inView.minY * scale, width: inView.width * scale, height: inView.height * scale
        )
    }
}
