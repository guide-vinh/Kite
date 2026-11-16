import AppKit
import Foundation
import TerminalCore
@testable import TerminalKit
import Testing

/// M3, TE-PERF-03 (brief T17): 200 printable keys typed through the view's real key path (`keyDown(with:)` with
/// synthesized `NSEvent`s, delivered to the view only) into `cat -u` with the terminal's echo off, so every glyph on
/// screen is cat's own output. Per key: from just before `keyDown` to the end of the `draw(_:)` of the first frame
/// whose rows show the glyph where the cursor was. The display link does not tick offscreen: after each coalesced
/// wake the test calls what the link calls (`TermPerfSessionHost.presentFrame()`), so the time excludes waiting for
/// the next display refresh and the compositor. Return (every `keysPerLine` keys) is not measured. 3 runs, fresh
/// session each; per run median and p99, then min / median / max of each.
@MainActor
@Suite(.serialized, .enabled(if: TermPerfReport.isEnabled, TermPerfReport.disabledComment))
struct TerminalKeystrokePerformanceTests {
    static let columns = 80
    static let rows = 24
    static let keyCount = 200
    static let keysPerLine = 40
    static let keyTimeout: Duration = .seconds(5)
    static let characters = Array("abcdefghijklmnopqrstuvwxyz")
    static let returnKey = Array("\r".utf8)

    @Test func keystrokeToGlyph() async throws {
        var medians: [Double] = []
        var p99s: [Double] = []
        for run in 1 ... TermPerfReport.runs {
            let times = try await Self.typeOnce()
            let median = TermPerfReport.median(times)
            let p99 = TermPerfReport.p99(times)
            TermPerfReport.run("keystroke", run: run, [("median-ms", median), ("p99-ms", p99)])
            medians.append(median)
            p99s.append(p99)
        }
        let note = "\(Self.keyCount) keys into cat -u, \(Self.columns)x\(Self.rows), keyDown to end of draw"
        TermPerfReport.summary("keystroke-median", unit: "ms", values: medians, note: note)
        TermPerfReport.summary("keystroke-p99", unit: "ms", values: p99s, note: note)
    }

    /// One run: the per-key times in milliseconds.
    private static func typeOnce() async throws -> [Double] {
        let host = try TermPerfSessionHost(columns: columns, rows: rows)
        defer { host.close() }
        try await host.start()
        KiteSessionTestSupport.type("stty -icanon -echo min 1 time 0; cat -u", into: host.session)
        let catRuns = try await KiteSessionTestSupport.waitForActivity(of: host.session) { activity in
            guard case let .running(names, _, _) = activity else {
                return false
            }
            return names.contains("cat")
        }
        try #require(catRuns)
        try await settle(host) { host.view.cursor.column == 0 }
        var times: [Double] = []
        for index in 0 ..< keyCount {
            if index > 0, index.isMultiple(of: keysPerLine) {
                host.view.send(returnKey)
                try await settle(host) { host.view.cursor.column == 0 }
            }
            try await times.append(TermPerfReport.milliseconds(timeKey(characters[index % characters.count], host)))
        }
        return times
    }

    /// Types `character` and waits for the first drawn frame that shows it where the cursor was.
    private static func timeKey(_ character: Character, _ host: TermPerfSessionHost) async throws -> Duration {
        let position = host.view.cursor
        let event = try keyEvent(String(character), window: host.window)
        let clock = ContinuousClock()
        let start = clock.now
        host.view.keyDown(with: event)
        var seenWakes = host.wakeCount
        while clock.now - start < keyTimeout {
            await Task.yield()
            guard host.wakeCount != seenWakes else {
                continue
            }
            seenWakes = host.wakeCount
            if host.presentFrame(), host.text(at: position) == String(character) {
                return clock.now - start
            }
        }
        Issue.record("the glyph was not drawn within \(keyTimeout)")
        return keyTimeout
    }

    /// Presents frames until `condition` holds after a drawn frame (or it already holds).
    private static func settle(_ host: TermPerfSessionHost, _ condition: () -> Bool) async throws {
        let settled = try await TerminalTestSupport.waitUntil {
            host.presentFrame()
            return condition() && host.view.isDisplayLinkPaused
        }
        try #require(settled)
    }

    /// A key-down as `GridInputHarness` builds it (`characters == charactersIgnoringModifiers`), never posted.
    private static func keyEvent(_ text: String, window: NSWindow) throws -> NSEvent {
        try #require(NSEvent.keyEvent(
            with: .keyDown,
            location: .zero,
            modifierFlags: [],
            timestamp: ProcessInfo.processInfo.systemUptime,
            windowNumber: window.windowNumber,
            context: nil,
            characters: text,
            charactersIgnoringModifiers: text,
            isARepeat: false,
            keyCode: 0
        ))
    }
}
