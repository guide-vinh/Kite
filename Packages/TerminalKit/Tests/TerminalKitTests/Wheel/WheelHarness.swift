import AppKit
import Foundation
import Testing

/// Drives one trackpad swipe (`WheelSwipe`) into an engine's view and measures the main thread (brief KX-07). Per
/// display frame: (streaming) one chunk of output and the main thread's work for it, the frame's scroll events, a
/// wait of one 60 Hz frame (SwiftTerm queues its display update on the main queue), then AppKit's display cycle.
@MainActor
enum WheelHarness {
    static let scale: CGFloat = 2
    static let fontName = "Menlo-Regular"
    static let fontSize: Double = 13
    /// The window's size before it is fitted to the grid.
    static let windowSize = NSSize(width: 640, height: 480)
    static let frameWait: Duration = .microseconds(16667)
    static let frameBudgetMs = 1000.0 / 60
    /// Parity stream frames fed before the swipe: the classic stream fills the 10 000-line scrollback by then.
    static let fillFrames = 2000
    /// `KX07_ON_SCREEN=1` orders the windows on screen (never key, never activated), so the window server reads the
    /// layers' surfaces as it does in the app.
    static let isOnScreen = ProcessInfo.processInfo.environment["KX07_ON_SCREEN"] != nil
    /// The grid: the parity stream's 120 x 40, or `KX07_GRID=<columns>x<rows>` (a full-screen window's terminal).
    static let grid: (columns: Int, rows: Int) = {
        let parts = (ProcessInfo.processInfo.environment["KX07_GRID"] ?? "").split(separator: "x")
            .compactMap { Int($0) }
        return parts.count == 2 ? (parts[0], parts[1]) : (ParityStream.columns, ParityStream.rows)
    }()

    static var columns: Int {
        grid.columns
    }

    static var rows: Int {
        grid.rows
    }

    enum Case: String, CaseIterable {
        /// Main screen, scrolling the scrollback after output stopped.
        case classicIdle = "classic-idle"
        /// Main screen, scrolling the scrollback while output streams.
        case classicStreaming = "classic-streaming"
        /// The fullscreen renderer (alternate screen, mouse 1000/1002/1003/1006) while it repaints: wheel reports.
        case fullscreenReports = "fullscreen-reports"
        /// The alternate screen with alternate scroll (1007) and no mouse reporting: arrow keys.
        case alternateScroll = "alternate-scroll"

        var shape: ParityStream.Shape {
            self == .fullscreenReports ? .fullscreen : .classic
        }

        var streams: Bool {
            self == .classicStreaming || self == .fullscreenReports
        }
    }

    struct Run {
        var events: [Double] = []
        var frames: [Double] = []
        var displays: [Double] = []
        var renders: [Double] = []
        /// Main-thread CPU during the frame's wait (SwiftTerm's queued display update, AppKit's own cycle).
        var waits: [Double] = []
        /// Wall-clock ms of each display (a wait on a surface the window server reads shows here, not in CPU).
        var displayWalls: [Double] = []
        var eventCount = 0
        var bytes = 0
        var lines = 0
        var redrawnRows: [Int] = []
    }

    /// Fills the driver's view for `testCase`.
    static func prepare(_ driver: some WheelEngineDriver, _ testCase: Case) {
        let stream = ParityStream.stream(testCase.shape)
        for chunk in stream.frames.prefix(fillFrames) {
            _ = driver.feed(chunk)
        }
        if testCase == .alternateScroll {
            _ = driver.feed(Array("\u{1B}[?1049h\u{1B}[?1007h\u{1B}[Halternate screen".utf8))
        }
        driver.display()
    }

    /// One swipe up then one swipe down.
    static func swipe(_ driver: some WheelEngineDriver, _ testCase: Case) async throws -> Run {
        var run = Run()
        let chunks = ParityStream.stream(testCase.shape).frames.dropFirst(fillFrames)
        var chunkIndex = chunks.startIndex
        let bytesBefore = driver.sentBytes
        let drawsBefore = driver.redrawnRows.count
        for direction in [1.0, -1.0] {
            let swipe = WheelSwipe(direction: direction)
            let start = driver.scrollPosition
            for frame in swipe.frames {
                var chunk: [UInt8]?
                if testCase.streams, chunkIndex < chunks.endIndex {
                    chunk = chunks[chunkIndex]
                    chunkIndex += 1
                }
                try await measureFrame(driver, frame, chunk: chunk, into: &run)
            }
            run.lines += abs(driver.scrollPosition - start)
            run.eventCount += swipe.eventCount
        }
        run.bytes = driver.sentBytes - bytesBefore
        run.redrawnRows = Array(driver.redrawnRows.dropFirst(drawsBefore))
        return run
    }

    private static func measureFrame(
        _ driver: some WheelEngineDriver, _ events: [NSEvent], chunk: [UInt8]?, into run: inout Run
    ) async throws {
        let render = chunk.map { driver.feed($0) } ?? 0
        let eventsStart = ParityFrameTimes.threadMilliseconds()
        for event in events {
            let start = ParityFrameTimes.threadMilliseconds()
            autoreleasepool {
                driver.wheel(event)
            }
            run.events.append(ParityFrameTimes.threadMilliseconds() - start)
        }
        // Displayed before the wait: the main run loop would otherwise run AppKit's display cycle inside the wait.
        let displayStart = ParityFrameTimes.threadMilliseconds()
        let wallStart = ContinuousClock.now
        driver.display()
        run.displayWalls.append(TermPerfReport.seconds(ContinuousClock.now - wallStart) * 1000)
        let waitStart = ParityFrameTimes.threadMilliseconds()
        try await Task.sleep(for: frameWait)
        let end = ParityFrameTimes.threadMilliseconds()
        run.renders.append(render)
        run.displays.append(waitStart - displayStart)
        run.waits.append(end - waitStart)
        run.frames.append(render + (displayStart - eventsStart) + (waitStart - displayStart) + (end - waitStart))
    }

    /// The run's `KITE-TERM-PERF` fields.
    static func fields(_ run: Run) -> [(String, Double)] {
        let drew = run.redrawnRows.count
        return [
            ("event-median-ms", TermPerfReport.median(run.events)), ("event-p99-ms", TermPerfReport.p99(run.events)),
            ("frame-median-ms", TermPerfReport.median(run.frames)), ("frame-p99-ms", TermPerfReport.p99(run.frames)),
            ("frame-max-ms", run.frames.max() ?? 0),
            ("frames-over-budget", Double(run.frames.filter { $0 > frameBudgetMs }.count)),
            ("display-median-ms", TermPerfReport.median(run.displays)),
            ("display-p99-ms", TermPerfReport.p99(run.displays)),
            ("render-median-ms", TermPerfReport.median(run.renders)),
            ("display-wall-median-ms", TermPerfReport.median(run.displayWalls)),
            ("display-wall-p99-ms", TermPerfReport.p99(run.displayWalls)),
            ("wait-median-ms", TermPerfReport.median(run.waits)), ("wait-p99-ms", TermPerfReport.p99(run.waits)),
            ("frames", Double(run.frames.count)), ("events", Double(run.eventCount)),
            ("layer-updates", Double(drew)),
            ("redrawn-rows-median", drew == 0 ? 0 : TermPerfReport.median(run.redrawnRows.map(Double.init))),
            ("lines", Double(run.lines)), ("bytes", Double(run.bytes)),
            ("bytes-per-event", Double(run.bytes) / Double(max(1, run.eventCount))),
        ]
    }
}
