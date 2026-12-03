import AppKit
import CoreKit
@testable import Kite
import SwiftUI
import Testing

/// The render harness keeps the terminal tab strip (brief 49 fix round 3): `SnapshotRenderer.capture` of a terminal
/// panel whose strip sits above real terminal views (each engine, TE-MIG-03) shows the strip, whether the terminal
/// views are drawn by the window's own pass or from captures of their own (`terminalViews:`), and with or without
/// scrollback beyond the visible rows. In 21 renders of step 49 the strip's band showed the terminal background
/// instead: the failed-command marks' placement leaves SwiftTerm's view unclipped (`clipsToBounds = false`), and in the
/// window's shared bitmap context it drew its background and scrolled-off rows above its bounds.
///
/// The strip's band (the window above the terminal views' host) must match, pixel for pixel, the same window drawn
/// with every terminal view hidden, and hold the tab titles (pixels unlike the terminal background).
@MainActor
@Suite(.tags(.rendering), .runsRendering)
struct TerminalStripCaptureTests {
    private static let tabTitles = ["zsh — Kite", "zsh — Packages"]
    private static let panelSize = NSSize(width: Layout.windowDefaultWidth, height: 420)
    /// Lines fed for the scrollback case: well beyond the rows of a 420-point panel.
    private static let scrollbackLines = 200
    /// A channel difference at or below this many 8-bit steps counts as colour-conversion noise (`PixelDiff`).
    private static let noiseLevel = PixelDiff.noiseLevel
    /// The fewest pixels of the band that must differ from the terminal background (the tab titles' glyphs).
    private static let minimumStripPixels = 100

    @Test(arguments: TerminalEngineChoice.allCases, [(false, false), (false, true), (true, false), (true, true)])
    func stripSurvivesTheCapture(engine: TerminalEngineChoice, drawing: (Bool, Bool)) async throws {
        let (scrollback, terminalViewsDrawnAlone) = drawing
        for (appearanceName, appearance) in SnapshotRenderer.appearances {
            let label = "\(engine) \(appearanceName) scrollback \(scrollback) alone \(terminalViewsDrawnAlone)"
            let output = SampleTerminalOutput(engine: engine)
            let fixture = TerminalTestFixture()
            fixture.sessionProvider.queued = output.sessions(titles: Self.tabTitles)
            await fixture.loader.load()
            let terminal = fixture.makeViewModel()
            let window = SnapshotRenderer.window(
                with: TerminalPanelView(viewModel: terminal), appearance: appearance, size: Self.panelSize
            )
            await SnapshotSessions.openTabs(Self.tabTitles.count, in: terminal)
            try await Task.sleep(for: SnapshotRenderer.settleTime)
            output.feedSample(scrollback ? Self.longSample : SampleTerminalOutput.sample)
            let views = output.realSessions.compactMap { $0.view as? NSView }
            let backdrop = Self.backdrop(appearance)
            let image = try #require(await SnapshotRenderer.capture(
                window, backdrop: backdrop, terminalViews: terminalViewsDrawnAlone ? views : []
            ))
            try expectStrip(in: image, window: window, views: views, backdrop: backdrop, label: label)
            terminal.terminateAll()
            window.close()
        }
    }

    /// The band above the shown terminal view's host equals the window drawn without terminal views, and is not plain
    /// terminal background.
    private func expectStrip(
        in image: NSBitmapImageRep, window: NSWindow, views: [NSView], backdrop: CGColor, label: String
    ) throws {
        let frameView = try #require(window.contentView?.superview ?? window.contentView)
        let shown = try #require(views.first { !$0.isHiddenOrHasHiddenAncestor })
        let host = try #require(shown.superview)
        let hostRect = frameView.convert(host.bounds, from: host)
        let hostTop = frameView.isFlipped ? hostRect.minY : frameView.bounds.height - hostRect.maxY
        let scale = CGFloat(image.pixelsWide) / frameView.bounds.width
        let bandRows = Int((hostTop * scale).rounded(.down))
        #expect(bandRows > 0, "\(label): no band above the terminal")
        // Every real terminal view of either engine (`views`), as the window drawn without terminals.
        let hidden = TerminalViewCapture.hide(views)
        let plain = Self.drawn(frameView).flatMap { SnapshotRenderer.flatten($0, onto: backdrop) }
        TerminalViewCapture.show(hidden)
        let captured = try #require(Self.rgba(image))
        let reference = try #require(plain.flatMap(Self.rgba))
        #expect(captured.width == reference.width && captured.height == reference.height, "\(label): sizes differ")
        let background = Self.rgba(of: backdrop)
        var differing = 0, stripPixels = 0
        for pixel in 0 ..< min(bandRows * captured.width, captured.bytes.count / 4, reference.bytes.count / 4) {
            let offset = pixel * 4
            let got = Array(captured.bytes[offset ..< offset + 4])
            if Self.delta(got, Array(reference.bytes[offset ..< offset + 4])) > Self.noiseLevel {
                differing += 1
            }
            if Self.delta(got, background) > Self.noiseLevel {
                stripPixels += 1
            }
        }
        #expect(differing == 0, "\(label): \(differing) strip band pixels differ from the window without terminals")
        #expect(stripPixels >= Self.minimumStripPixels, "\(label): the strip band is plain terminal background")
    }

    private static var longSample: String {
        (1 ... scrollbackLines).map { "line \($0) of the restored output" }.joined(separator: "\r\n")
            + "\r\n" + SampleTerminalOutput.sample
    }

    private static func backdrop(_ appearance: NSAppearance.Name) -> CGColor {
        var color = KiteTheme.nsColor(.terminalBackground).cgColor
        (NSAppearance(named: appearance) ?? NSAppearance.currentDrawing()).performAsCurrentDrawingAppearance {
            color = KiteTheme.nsColor(.terminalBackground).cgColor
        }
        return color
    }

    private static func drawn(_ view: NSView) -> NSBitmapImageRep? {
        view.window?.layoutIfNeeded()
        view.window?.displayIfNeeded()
        guard let bitmap = view.bitmapImageRepForCachingDisplay(in: view.bounds) else {
            return nil
        }
        view.cacheDisplay(in: view.bounds, to: bitmap)
        return bitmap
    }

    /// RGBA8 sRGB bytes of `bitmap`, row 0 at the top.
    private static func rgba(_ bitmap: NSBitmapImageRep) -> (width: Int, height: Int, bytes: [UInt8])? {
        guard let image = bitmap.cgImage, let space = CGColorSpace(name: CGColorSpace.sRGB) else {
            return nil
        }
        var bytes = [UInt8](repeating: 0, count: image.width * image.height * 4)
        let drawn = bytes.withUnsafeMutableBytes { buffer -> Bool in
            guard let context = CGContext(
                data: buffer.baseAddress, width: image.width, height: image.height, bitsPerComponent: 8,
                bytesPerRow: image.width * 4, space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
            ) else {
                return false
            }
            context.draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height))
            return true
        }
        return drawn ? (image.width, image.height, bytes) : nil
    }

    private static func rgba(of color: CGColor) -> [UInt8] {
        let srgb = color.converted(
            to: CGColorSpace(name: CGColorSpace.sRGB) ?? CGColorSpaceCreateDeviceRGB(), intent: .defaultIntent,
            options: nil
        )
        let components = srgb?.components ?? []
        return (0 ..< 4).map { index in
            UInt8((min(max(index < components.count ? components[index] : 1, 0), 1) * 255).rounded())
        }
    }

    private static func delta(_ lhs: [UInt8], _ rhs: [UInt8]) -> Int {
        zip(lhs, rhs).map { abs(Int($0) - Int($1)) }.max() ?? 0
    }
}
