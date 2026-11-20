import AppKit
import QuartzCore
import SwiftTerm
@testable import TerminalKit
import Testing

/// SwiftTerm for the wheel harness (brief KX-07): the real session view (`KiteTerminalView`), never started, 120 ×
/// 40 (or `KX07_GRID`), 10 000 lines, Menlo 13, dark, in a window of scale 2 with its window-server window (as
/// `SwiftTermAgentEngine`, undeferred so AppKit's display cycle draws its layer), shown with `KX07_ON_SCREEN`.
@MainActor
final class WheelSwiftTermDriver: WheelEngineDriver {
    let session: SwiftTermSession
    private let window: FixedScaleWindow
    private let spy = SpyTerminalDelegate()

    let name = "swiftterm"
    let redrawnRows: [Int] = []

    var terminalView: KiteTerminalView {
        session.terminalView
    }

    var terminal: SwiftTerm.Terminal {
        terminalView.getTerminal()
    }

    init() throws {
        _ = NSApplication.shared
        let configuration = try TerminalTestSupport.isolatedConfiguration(
            directory: FileManager.default.temporaryDirectory, shell: TerminalTestSupport.systemShell()
        )
        session = TerminalTestSupport.makeSession(configuration)
        session.delegateProxy.target = spy
        try session.apply(theme: KiteSkyTheme.theme(.dark))
        window = FixedScaleWindow(scale: WheelHarness.scale, size: WheelHarness.windowSize, deferred: false)
        window.appearance = NSAppearance(named: .darkAqua)
        window.contentView = terminalView
        session.apply(fontName: WheelHarness.fontName, size: WheelHarness.fontSize)
        terminalView.resize(cols: WheelHarness.columns, rows: WheelHarness.rows)
        window.setContentSize(terminalView.getOptimalFrameSize().size)
        if WheelHarness.isOnScreen {
            window.orderFrontRegardless() // shown, never made key or activated
        }
        window.makeFirstResponder(terminalView)
        session.followScrollback(TerminalScrollbackLength(lines: ParityStream.scrollbackLines))
        try #require(terminal.cols == WheelHarness.columns && terminal.rows == WheelHarness.rows)
    }

    func close() {
        window.orderOut(nil)
        window.contentView = nil
    }

    /// The pty path (`dataReceived`), which runs on the main queue in the app.
    func feed(_ chunk: [UInt8]) -> Double {
        let start = ParityFrameTimes.threadMilliseconds()
        autoreleasepool {
            terminalView.dataReceived(slice: chunk[...])
        }
        return ParityFrameTimes.threadMilliseconds() - start
    }

    func wheel(_ event: NSEvent) {
        terminalView.scrollWheel(with: event)
    }

    func display() {
        autoreleasepool {
            window.displayIfNeeded()
            CATransaction.flush()
        }
    }

    var sentBytes: Int {
        spy.sentBytes.count
    }

    /// Toward older lines: the shown top line, negated (compare two readings).
    var scrollPosition: Int {
        -terminal.buffer.yDisp
    }
}
