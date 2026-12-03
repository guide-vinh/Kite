import AppKit
import CoreKit
import Foundation
import TerminalCore
@testable import TerminalKit
import Testing

/// The T12 renders (brief T12 B test 6), Kite Sky light and dark at 2×: a ⌘-hovered URL wrapped over two rows with
/// its underline, and the find bar over the grid with every match highlighted and the current one opaque. Basic
/// pixel facts are checked in every run; with `KITE_SNAPSHOT_DIR=<dir>` the PNGs are written there as
/// `t12-<sample>-<light|dark>@2x.png` for a person to look at (nothing is compared against stored images).
@MainActor
struct TerminalLinkFindSnapshotTests {
    static let scale: CGFloat = 2
    static let columns = 32
    static let rows = 5
    static let linkText = "$ open \u{1B}]8;;https://kite.example/docs\u{1B}\\docs\u{1B}]8;;\u{1B}\\\r\n"
        + "see https://example.com/a/very/long/path.html ok\r\n\u{1B}[32m$\u{1B}[0m "
    static let findText = "Kite tìm kiếm: kite, KITE, kites\r\nxin chào Việt Nam\r\n\u{1B}[1mkite\u{1B}[0m runs\r\n"
        + "no match here\r\nlast kite"
    static let findSize = CGSize(width: 520, height: 150)

    private static func write(_ data: Data, name: String) throws {
        guard let directory = TerminalRenderSnapshotTests.snapshotDirectory else {
            return
        }
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        try data.write(to: directory.appending(path: name))
    }

    @Test(arguments: KiteSkyTheme.Variant.allCases)
    func linkHover(variant: KiteSkyTheme.Variant) throws {
        let engine = TerminalEngine(columns: Self.columns, rows: Self.rows)
        engine.feed(Array(Self.linkText.utf8))
        let reader = engine.reader()
        let target = try #require(
            TerminalLinkHit.link(at: TerminalTextPosition(line: reader.screenFirstLine + 1, column: 10), in: reader)
        )
        #expect(target.cellRanges.count == 2, "the URL wraps onto the next row")
        let renderer = try RenderTestSupport.renderer(scale: Self.scale, variant: variant)
        let rows = engine.takeFrame().renderRows
        var overlay = TerminalOverlayDrawState(firstLine: reader.screenFirstLine)
        overlay.link = target.cellRanges
        let size = CGSize(
            width: CGFloat(Self.columns) * renderer.metrics.cellWidth,
            height: CGFloat(Self.rows) * renderer.metrics.cellHeight
        )
        let canvas = try OffscreenCanvas(size: size, scale: Self.scale)
        renderer.draw(
            rows: rows, in: canvas.context, clip: CGRect(origin: .zero, size: size), cursor: nil, overlay: overlay
        )
        let metrics = renderer.metrics
        for range in target.cellRanges {
            let cell = renderer.cellRect(row: range.lowerBound.line - reader.screenFirstLine, column: 5)
            let probe = CGPoint(x: cell.minX + 0.5, y: cell.minY + metrics.underlineTop + metrics.lineThickness / 2)
            #expect(canvas.pixel(atPoint: probe) == renderer.palette.foreground, "\(variant)")
        }
        // No underline under the OSC 8 link, which is not hovered.
        let docs = renderer.cellRect(row: 0, column: 8)
        let below = CGPoint(x: docs.minX + 0.5, y: docs.minY + metrics.underlineTop + metrics.lineThickness / 2)
        #expect(canvas.pixel(atPoint: below) == renderer.palette.background, "\(variant)")
        try Self.write(canvas.pngData(), name: "t12-link-hover-\(variant.rawValue)@\(Int(Self.scale))x.png")
    }

    @Test(.tags(.rendering), .runsRendering, arguments: KiteSkyTheme.Variant.allCases)
    func findHighlights(variant: KiteSkyTheme.Variant) async throws {
        let harness = try GridMouseHarness(variant: variant, frame: NSRect(origin: .zero, size: Self.findSize))
        harness.feed(Self.findText)
        let driver = FindTestDriver(harness: harness)
        driver.perform(.showFindInterface)
        try await driver.search("kite")
        #expect(try driver.matchCount() == 6)
        let rep = try Self.cacheDisplay(harness.view)
        let background = harness.view.renderer.palette.background
        let metrics = harness.view.renderer.metrics
        func corner(row: Int, column: Int) -> TerminalRGB {
            Self.pixel(in: rep, at: CGPoint(
                x: CGFloat(column) * metrics.cellWidth + 1, y: CGFloat(row) * metrics.cellHeight + 1
            ))
        }
        let current = corner(row: 0, column: 0)
        let other = corner(row: 2, column: 0)
        #expect(current != background, "\(variant)")
        #expect(other != background && other != current, "\(variant)")
        #expect(corner(row: 3, column: 0) == background, "\(variant)")
        let png = try #require(rep.representation(using: .png, properties: [:]))
        try Self.write(png, name: "t12-find-highlights-\(variant.rawValue)@\(Int(Self.scale))x.png")
    }

    /// Round 3: the find bar as the level-3 card in Kite Sky's card colours (`themes.json` ContentBackground,
    /// PanelStroke, ChipShadow, OverlayShadow, SecondaryLabel), written as `fgR3-terminal-find-card-<variant>@2x.png`.
    /// The capture shows the fill and edge; shadows are layer effects it does not draw. The fill is checked.
    @Test(.tags(.rendering), .runsRendering, arguments: KiteSkyTheme.Variant.allCases)
    func findCard(variant: KiteSkyTheme.Variant) async throws {
        let harness = try GridMouseHarness(variant: variant, frame: NSRect(origin: .zero, size: Self.findSize))
        harness.feed(Self.findText)
        let isLight = variant == .light
        let colors = TerminalFindBarColors(
            fill: TerminalColor(rgb: isLight ? 0xFBFDFF : 0x18212C),
            stroke: isLight ? TerminalColor(rgb: 0x14243A, alpha: 0.10) : TerminalColor(rgb: 0xFFFFFF, alpha: 0.14),
            contactShadow: TerminalColor(rgb: isLight ? 0x14243A : 0x000000, alpha: isLight ? 0.12 : 0.45),
            ambientShadow: TerminalColor(rgb: isLight ? 0x14243A : 0x000000, alpha: isLight ? 0.22 : 0.65),
            secondaryText: TerminalColor(rgb: isLight ? 0x4E6077 : 0x9FB2C8)
        )
        harness.view.findBarColors = colors
        let driver = FindTestDriver(harness: harness)
        driver.perform(.showFindInterface)
        try await driver.search("kite")
        let rep = try Self.cacheDisplay(harness.view)
        let bar = try driver.bar()
        let inside = Self.pixel(in: rep, at: CGPoint(x: bar.frame.midX, y: bar.frame.minY + 2))
        #expect(inside == TerminalRenderColors.rgb(colors.fill), "\(variant)")
        let png = try #require(rep.representation(using: .png, properties: [:]))
        try Self.write(png, name: "fgR3-terminal-find-card-\(variant.rawValue)@\(Int(Self.scale))x.png")
    }

    /// The view and its subviews (the find bar) drawn offscreen at `scale`, as the window would show them.
    private static func cacheDisplay(_ view: NSView) throws -> NSBitmapImageRep {
        view.layoutSubtreeIfNeeded()
        let rep = try #require(NSBitmapImageRep(
            bitmapDataPlanes: nil,
            pixelsWide: Int(view.bounds.width * scale),
            pixelsHigh: Int(view.bounds.height * scale),
            bitsPerSample: 8,
            samplesPerPixel: 4,
            hasAlpha: true,
            isPlanar: false,
            colorSpaceName: .deviceRGB,
            bytesPerRow: 0,
            bitsPerPixel: 0
        ))
        rep.size = view.bounds.size
        view.cacheDisplay(in: view.bounds, to: rep)
        return rep
    }

    /// The colour of the device pixel under `point` (view points, from the top left), in sRGB.
    private static func pixel(in rep: NSBitmapImageRep, at point: CGPoint) -> TerminalRGB {
        let x = Int(point.x * scale), y = Int(point.y * scale)
        guard let color = rep.colorAt(x: x, y: y)?.usingColorSpace(.sRGB) else {
            return TerminalRGB(red: 0, green: 0, blue: 0)
        }
        func channel(_ value: CGFloat) -> UInt8 {
            UInt8((min(max(value, 0), 1) * 255).rounded())
        }
        return TerminalRGB(
            red: channel(color.redComponent), green: channel(color.greenComponent), blue: channel(color.blueComponent)
        )
    }
}
