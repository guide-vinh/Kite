import AppKit
import CoreKit
import EditorKit
@testable import Kite
import Testing

/// Find marks its matches on screen (brief 29B r4 fix 1, F1). Checked in pixels: the bar's count was right while no
/// match was marked. Text is typed into the real bar as real key events, in unified and split, light and dark.
@MainActor
@Suite(.tags(.rendering), .runsRendering, .serialized)
struct DiffFindPixelTests {
    private static let search = "count"
    /// Pixels a match's plate covers at the least; one plate of five characters covers far more.
    private static let minimumPixels = 200
    private static let bright = 0.9
    private static let dim = 0.5
    private static let orangeGreen = 0.75

    private static var result: GitDiffResult {
        .diff(GitFileDiff(change: .modified, hunks: DiffSnapshotSample.hunks))
    }

    /// How many pixels of `view`'s visible part pass `test`.
    private func pixels(in view: NSView, window: NSWindow, where test: (RGBA) -> Bool) throws -> Int {
        let content = try #require(window.contentView)
        let rect = view.convert(view.visibleRect, to: content)
        let top = content.isFlipped ? rect : NSRect(
            x: rect.minX, y: content.bounds.height - rect.maxY, width: rect.width, height: rect.height
        )
        return PixelProbe.colors(in: window, rect: top).filter(test).count
    }

    /// The find highlight: red and green at full, little blue. By hue, as the render's colour space moves the system
    /// colours (measured: #FFFF00 lands at 1.00 0.99 0.40). No theme's band or syntax colour comes near.
    private func isYellow(_ color: RGBA) -> Bool {
        color.red > Self.bright && color.green > Self.bright && color.blue < Self.dim
    }

    /// The current match's `systemOrange`: full red, green about halfway.
    private func isOrange(_ color: RGBA) -> Bool {
        color.red > Self.bright && color.green > Self.dim && color.green < Self.orangeGreen && color.blue < Self.dim
    }

    /// `current` is the column holding the current match: in a split diff the first match in reading order is the
    /// left column's, wherever the bar is.
    private func expectMarks(in view: NSView, current currentView: NSView, window: NSWindow) async throws {
        try await Task.sleep(for: SnapshotRenderer.settleTime)
        let others = try pixels(in: view, window: window, where: isYellow)
        let current = try pixels(in: currentView, window: window, where: isOrange)
        #expect(others >= Self.minimumPixels, "the other matches are marked")
        #expect(current >= Self.minimumPixels, "the current match is marked differently")
    }

    @Test(arguments: [DiffViewStyle.unified, .split], [NSAppearance.Name.aqua, .darkAqua])
    func matchesShow(style: DiffViewStyle, appearance: NSAppearance.Name) async throws {
        try await DiffHostedWindow.keepingFindPasteboard {
            let hosted = try await DiffHostedWindow.open(result: Self.result, style: style, appearance: appearance)
            let columns = await hosted.columns()
            let column = try #require(columns.last)
            try hosted.click(column, at: NSPoint(x: 60, y: 30)) // In split: the find bar opens on the focused column.
            let handle = try #require(hosted.handle)
            handle.perform(.showFindInterface)
            try await hosted.search(for: Self.search)
            let first = try #require(columns.first)
            try await expectMarks(in: column, current: first, window: hosted.window)
            await hosted.close()
        }
    }

    @Test func withoutTheBarNothingIsMarked() async throws {
        let hosted = try await DiffHostedWindow.open(result: Self.result)
        let column = try #require(await hosted.columns().first)
        try await Task.sleep(for: SnapshotRenderer.settleTime)
        #expect(try pixels(in: column, window: hosted.window, where: isYellow) == 0)
        #expect(try pixels(in: column, window: hosted.window, where: isOrange) == 0)
        await hosted.close()
    }
}
