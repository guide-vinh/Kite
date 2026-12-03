import AppKit
@testable import TerminalKit
import Testing

/// Engine: SwiftTerm. The cell width is the base font's "W" advance snapped to the device pixels of the view's
/// window, whatever screen had keyboard focus when the font was set (SwiftTerm reads `NSScreen.main` for a view
/// without a window) and whatever the font cascade (`⎿` from the cell-fitted STIX entry) has drawn before (step 43
/// report 10).
///
/// Size: 12.5 pt, the app's default, where the advance (7.73 pt) snaps to 8.0 pt at 1× and to 7.5 pt at 2×, so a
/// width measured against the wrong scale shows. Windows report a fixed scale (`FixedScaleWindow`), so no test
/// depends on the host's displays.
@MainActor
@Suite(.tags(.rendering), .runsRendering)
struct SwiftTermCellWidthTests {
    private static let fontSize: Double = 12.5
    private nonisolated static let scales: [CGFloat] = [1, 2]
    private static let repetitions = 50
    private static let viewSize = NSSize(width: 640, height: 200)
    private static let cornerSample = "\u{1B}[?25l\u{23BF}  Read 3 files \u{2514}\u{23BE}\u{273B}"

    private func makeSession() throws -> SwiftTermSession {
        let configuration = try TerminalTestSupport.isolatedConfiguration(
            directory: FileManager.default.temporaryDirectory,
            shell: TerminalTestSupport.systemShell()
        )
        let session = TerminalTestSupport.makeSession(configuration)
        session.terminalView.setFrameSize(Self.viewSize)
        session.apply(fontName: TerminalTestSupport.missingFontName, size: Self.fontSize)
        return session
    }

    /// The width the base font, without any cascade, gives at `scale`.
    private static func baseWidth(scale: CGFloat) -> CGFloat {
        let base = NSFont.monospacedSystemFont(ofSize: CGFloat(fontSize), weight: .regular)
        return KiteTerminalView.snappedCellWidth(of: base, scale: scale)
    }

    private static func cellWidth(of session: SwiftTermSession) throws -> CGFloat {
        session.terminalView.currentCellWidth
    }

    @Test func theSizeUnderTestSnapsDifferentlyAtEachScale() {
        #expect(Self.baseWidth(scale: 1) != Self.baseWidth(scale: 2))
    }

    @Test(arguments: scales)
    func cellsFollowTheWindowsScaleNotTheScaleWhenTheFontWasSet(scale: CGFloat) throws {
        let session = try makeSession()
        let window = FixedScaleWindow(scale: scale, size: Self.viewSize)
        window.contentView?.addSubview(session.terminalView)

        #expect(try Self.cellWidth(of: session) == Self.baseWidth(scale: scale))
        session.terminalView.removeFromSuperview()
    }

    @Test(arguments: scales)
    func cellsFollowAMoveToAWindowOfTheOtherScale(scale: CGFloat) throws {
        let session = try makeSession()
        let first = FixedScaleWindow(scale: scale, size: Self.viewSize)
        let other = FixedScaleWindow(scale: Self.scales.first { $0 != scale } ?? scale, size: Self.viewSize)
        first.contentView?.addSubview(session.terminalView)
        other.contentView?.addSubview(session.terminalView)

        #expect(try Self.cellWidth(of: session) == Self.baseWidth(scale: other.backingScaleFactor))
        session.terminalView.removeFromSuperview()
    }

    /// N session creations in one process, each after the previous one drew `⎿` and the other cascade symbols.
    @Test(arguments: scales)
    func everyNewSessionHasTheBaseFontsCellWidthAfterTheCornerWasDrawn(scale: CGFloat) throws {
        var widths: [CGFloat] = []
        for _ in 0 ..< Self.repetitions {
            let session = try makeSession()
            let window = FixedScaleWindow(scale: scale, size: Self.viewSize)
            window.contentView?.addSubview(session.terminalView)
            try widths.append(Self.cellWidth(of: session))
            session.terminalView.feed(text: Self.cornerSample)
            Self.draw(session.terminalView)
            session.terminalView.removeFromSuperview()
        }
        #expect(Set(widths) == [Self.baseWidth(scale: scale)], "widths \(Set(widths))")
    }

    private static func draw(_ view: NSView) {
        guard let rep = view.bitmapImageRepForCachingDisplay(in: view.bounds) else {
            Issue.record("No bitmap for the terminal view")
            return
        }
        view.cacheDisplay(in: view.bounds, to: rep)
    }
}
