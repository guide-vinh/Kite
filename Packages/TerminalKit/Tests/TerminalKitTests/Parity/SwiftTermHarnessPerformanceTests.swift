import AppKit
import CoreKit
import Foundation
import SwiftTerm
@testable import TerminalKit
import Testing

/// Brief KE-B item 5: SwiftTerm in the T17 harnesses, with test code only (`ParitySwiftTermSessionHost`), so its
/// numbers sit next to `TerminalCatPerformanceTests` (M2), `TerminalKeystrokePerformanceTests` (M3) and
/// `TerminalNewTabPerformanceTests` (M10) for the Kite engine. Same fixtures, sizes, run counts and end points;
/// what differs is said per test. Opt-in (`KITE_PERF_TESTS=1`), numbers only.
@MainActor
@Suite(.serialized, .enabled(if: TermPerfReport.isEnabled, TermPerfReport.disabledComment))
struct SwiftTermHarnessPerformanceTests {
    static let catColumns = 120
    static let catRows = 40
    static let keyColumns = 80
    static let keyRows = 24
    static let waitStep: Duration = .milliseconds(5)
    static let fileName = "kite-perf-cat.bin"
    static let markerPrefix = "kite-perf-"
    static let markerLength = 8
    static let keyCount = 200
    static let keysPerLine = 40
    static let keyTimeout: Duration = .seconds(5)
    static let characters = Array("abcdefghijklmnopqrstuvwxyz")

    // MARK: M2 cat

    /// `cat` of the generated 50 MB file, then `echo` of a sentinel; from typing the line to the first drawn frame
    /// whose rows show the sentinel (as M2). SwiftTerm parses on main, so the heartbeat gap includes the parsing.
    @Test(arguments: [TermPerfFixture.Kind.plain, .mixed])
    func cat(_ kind: TermPerfFixture.Kind) async throws {
        let data = Data(TermPerfFixture.make(kind))
        let limit = kind == .plain
            ? TerminalCatPerformanceTests.plainRunLimit : TerminalCatPerformanceTests.mixedRunLimit
        let metric = "swiftterm-cat-\(kind.rawValue)"
        var times: [Double] = []
        var gaps: [Double] = []
        for run in 1 ... TermPerfReport.runs {
            guard let result = try await Self.catOnce(data, limit: limit) else {
                TermPerfReport.notMeasured(metric, reason: "run \(run) took over \(limit)")
                return
            }
            TermPerfReport.run(metric, run: run, result)
            times.append(result[0].1)
            gaps.append(result[1].1)
        }
        let note = "\(data.count) bytes, \(Self.catColumns)x\(Self.catRows), "
            + "frames at \(TermPerfFrameDriver.framesPerSecond) Hz"
        TermPerfReport.summary(metric, unit: "s", values: times, note: note)
        TermPerfReport.summary("\(metric)-main-max-gap", unit: "ms", values: gaps, note: "heartbeat every 10 ms")
    }

    /// One run: seconds, main max gap, longest frame, frames; nil when the sentinel was not drawn within `limit`.
    private static func catOnce(_ data: Data, limit: Duration) async throws -> [(String, Double)]? {
        let host = try ParitySwiftTermSessionHost(columns: catColumns, rows: catRows)
        defer { host.close() }
        try data.write(to: host.directory.appending(path: fileName))
        try host.start()
        try await settle(host) { true }
        let marker = markerPrefix + UUID().uuidString.prefix(markerLength)
        let driver = ParitySwiftTermFrameDriver(host: host) { host.rowsContain(marker) }
        let heartbeat = TermPerfHeartbeat()
        heartbeat.start()
        driver.start()
        defer {
            driver.stop()
            heartbeat.stop()
        }
        let clock = ContinuousClock()
        let start = clock.now
        // The typed line shows the quotes; only the command's output has the marker without them.
        host.type("cat \(fileName); echo \(markerPrefix)\"\(marker.dropFirst(markerPrefix.count))\"")
        while driver.matchedAt == nil, clock.now - start < limit {
            try await Task.sleep(for: waitStep)
        }
        guard let shownAt = driver.matchedAt else {
            // Numbers only (no screen content): what the run reached before the limit.
            TermPerfReport.run("swiftterm-cat-timeout", run: 0, [
                ("frames", Double(driver.framesDrawn)), ("prefix-on-screen", host.rowsContain(markerPrefix) ? 1 : 0),
                ("marker-on-screen", host.rowsContain(marker) ? 1 : 0), ("pending", host.hasPendingUpdate ? 1 : 0),
                ("dirty", host.view.needsDisplay ? 1 : 0),
                ("y-disp", Double(host.terminal.buffer.yDisp)),
                ("cursor-y", Double(host.terminal.getCursorLocation().y)),
                ("running", host.session.exitStatus == nil ? 1 : 0),
            ])
            return nil
        }
        return [
            ("seconds", TermPerfReport.seconds(shownAt - start)),
            ("main-max-gap-ms", TermPerfReport.milliseconds(heartbeat.largestGap)),
            ("longest-frame-ms", TermPerfReport.milliseconds(driver.longestTick)),
            ("frames", Double(driver.framesDrawn)),
        ]
    }

    /// Presents frames until the shell's output has settled (no pending update, nothing dirty) and `condition` holds.
    private static func settle(_ host: ParitySwiftTermSessionHost, _ condition: () -> Bool) async throws {
        let settled = try await TerminalTestSupport.waitUntil {
            host.presentFrame()
            return !host.hasPendingUpdate && !host.view.needsDisplay && condition()
        }
        try #require(settled)
    }

    // MARK: M3 keystroke

    /// 200 keys through the view's real key path (`keyDown(with:)`) into `cat -u` with echo off (as M3): from just
    /// before `keyDown` to the end of the `displayIfNeeded()` after SwiftTerm marked the row showing the glyph where
    /// the cursor was (with typed input SwiftTerm runs `updateDisplay` at once, not 1/60 s later).
    @Test func keystrokeToGlyph() async throws {
        var medians: [Double] = []
        var p99s: [Double] = []
        for run in 1 ... TermPerfReport.runs {
            let (times, drawn) = try await Self.typeOnce()
            let median = TermPerfReport.median(times)
            let p99 = TermPerfReport.p99(times)
            TermPerfReport.run("swiftterm-keystroke", run: run, [
                ("median-ms", median), ("p99-ms", p99), ("keys-drawn-by-test", Double(drawn)),
            ])
            medians.append(median)
            p99s.append(p99)
        }
        let note = "\(Self.keyCount) keys into cat -u, \(Self.keyColumns)x\(Self.keyRows), keyDown to end of display"
        TermPerfReport.summary("swiftterm-keystroke-median", unit: "ms", values: medians, note: note)
        TermPerfReport.summary("swiftterm-keystroke-p99", unit: "ms", values: p99s, note: note)
    }

    /// One run: the per-key times in ms, and how many of the keys the test's `displayIfNeeded()` drew (the rest
    /// AppKit's own pass had drawn first).
    private static func typeOnce() async throws -> ([Double], Int) {
        let host = try ParitySwiftTermSessionHost(columns: keyColumns, rows: keyRows)
        defer { host.close() }
        try host.start()
        host.type("stty -icanon -echo min 1 time 0; cat -u")
        let catRuns = try await waitForCat(host)
        try #require(catRuns)
        try await settle(host) { host.terminal.getCursorLocation().x == 0 }
        var times: [Double] = []
        var drawn = 0
        for index in 0 ..< keyCount {
            if index > 0, index.isMultiple(of: keysPerLine) {
                host.view.send(txt: "\r")
                try await settle(host) { host.terminal.getCursorLocation().x == 0 }
            }
            let (time, drew) = try await timeKey(characters[index % characters.count], host)
            times.append(TermPerfReport.milliseconds(time))
            drawn += drew ? 1 : 0
        }
        return (times, drawn)
    }

    private static func waitForCat(_ host: ParitySwiftTermSessionHost) async throws -> Bool {
        for _ in 0 ..< TerminalTestSupport.pollLimit {
            if case let .running(names, _, _) = await host.session.foregroundActivity(), names.contains("cat") {
                return true
            }
            try await Task.sleep(for: TerminalTestSupport.pollInterval)
        }
        return false
    }

    private static func timeKey(
        _ character: Character, _ host: ParitySwiftTermSessionHost
    ) async throws -> (Duration, Bool) {
        let (column, row) = host.terminal.getCursorLocation()
        let event = try keyEvent(String(character), window: host.window)
        let clock = ContinuousClock()
        let start = clock.now
        host.view.keyDown(with: event)
        while clock.now - start < keyTimeout {
            await Task.yield()
            if host.text(row: row, column: column) == String(character), !host.hasPendingUpdate {
                let drew = host.presentFrame()
                return (clock.now - start, drew)
            }
        }
        Issue.record("the glyph was not drawn within \(keyTimeout)")
        return (keyTimeout, false)
    }

    private static func keyEvent(_ text: String, window: NSWindow) throws -> NSEvent {
        try #require(NSEvent.keyEvent(
            with: .keyDown, location: .zero, modifierFlags: [], timestamp: ProcessInfo.processInfo.systemUptime,
            windowNumber: window.windowNumber, context: nil, characters: text, charactersIgnoringModifiers: text,
            isARepeat: false, keyCode: 0
        ))
    }

    // MARK: M10 new tab

    /// `SwiftTermSessionProvider.makeSession` + `start()` on main (as M10). SwiftTerm spawns the shell inside
    /// `start()` on main (`startProcess`), so its number includes the spawn; Kite's spawn runs off main.
    @Test func makeSessionAndStart() async throws {
        let directory = try TerminalTestSupport.makeTemporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) } // test cleanup; failure is harmless
        let configuration = try TerminalTestSupport.isolatedConfiguration(
            directory: directory, shell: TerminalTestSupport.systemShell()
        )
        let appInit = TermPerfReport.milliseconds(ContinuousClock().measure { _ = NSApplication.shared })
        let provider = SwiftTermSessionProvider(loggerFactory: LoggerFactory(subsystem: "TerminalKitTests"))
        var times: [Double] = []
        for run in 1 ... TermPerfReport.runs {
            var session: (any TerminalSession)?
            let elapsed = try ContinuousClock().measure {
                let made = provider.makeSession(configuration: configuration)
                try made.start()
                session = made
            }
            let started = try #require(session)
            let milliseconds = TermPerfReport.milliseconds(elapsed)
            TermPerfReport.run("swiftterm-new-tab", run: run, [
                ("main-ms", milliseconds), ("app-init-ms", run == 1 ? appInit : 0),
            ])
            times.append(milliseconds)
            started.terminate()
            try await Task.sleep(for: TerminalTestSupport.settleInterval)
        }
        TermPerfReport.summary("swiftterm-new-tab", unit: "ms", values: times, note: "makeSession + start on main")
    }
}
