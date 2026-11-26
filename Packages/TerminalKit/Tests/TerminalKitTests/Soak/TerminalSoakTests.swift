import AppKit
import Foundation
@testable import TerminalCore
@testable import TerminalKit
import Testing

/// G10: Kite's terminal with agents left streaming all day. Four real `KiteTerminalSession`s (`TermPerfSessionHost`,
/// 120 × 40, default 10,000-line scrollback, windows never ordered on screen, so nothing takes focus) each get one
/// `SoakFixture` stream from its own feeder thread through the session's output pump, for `KITE_SOAK_SECONDS`. The
/// shells are not started: the feeders stand in for the PTY readers. One timer at the screen's refresh rate takes and
/// draws every view's frame (the display links); a 10 ms heartbeat on main counts gaps over 50 ms.
///
/// Every `KITE_SOAK_SAMPLE_SECONDS` it prints a `KITE-SOAK sample` line (`phys_footprint`, gaps, frames) and one
/// `KITE-SOAK stream` line per session: scrollback lines and bytes against their caps, and the restore record the App
/// would save at quit (`scrollbackText` with the App's caps, written by a `TerminalScrollbackStore` in a temp folder).
/// At the end: the worst gaps and the footprint after the sessions are released. Opt-in (`SoakConfiguration`,
/// `make soak-terminal`); it asserts only the caps, never a time.
@MainActor
@Suite(.serialized, .enabled(if: SoakConfiguration.isEnabled, SoakConfiguration.disabledComment))
struct TerminalSoakTests {
    private struct Run {
        let origin: ContinuousClock.Instant
        let hosts: [TermPerfSessionHost]
        let feeders: [SoakFeeder]
        let gaps: SoakGapRecorder
        let frames: SoakFrameDriver
        let store: TerminalScrollbackStore
        let storeFolder: URL
        let ids: [UUID]
    }

    private static let clock = ContinuousClock()

    @Test func fourStreamsStayBounded() async throws {
        let duration = try #require(SoakConfiguration.duration)
        let interval = SoakConfiguration.sampleInterval
        // As an app in use: no App Nap timer throttling and no idle system sleep during an overnight run.
        let activity = ProcessInfo.processInfo.beginActivity(options: .userInitiated, reason: "Terminal output soak")
        defer { ProcessInfo.processInfo.endActivity(activity) }
        let run = try Self.makeRun()
        let first = try await Self.sample(run)
        SoakReport.sample(first)
        run.gaps.start()
        run.frames.start()
        for (feeder, host) in zip(run.feeders, run.hosts) {
            feeder.start(into: host.session.pump)
        }
        var last = first
        while Self.clock.now - run.origin < duration {
            let remaining = duration - (Self.clock.now - run.origin)
            try await Task.sleep(for: min(interval, remaining))
            last = try await Self.sample(run)
            SoakReport.sample(last)
            Self.expectBounded(last)
        }
        try await Self.finish(run, last: last)
    }

    private static func makeRun() throws -> Run {
        let hosts = try SoakFixture.Kind.allCases.map { _ in
            try TermPerfSessionHost(columns: SoakConfiguration.columns, rows: SoakConfiguration.rows)
        }
        let folder = try TerminalTestSupport.makeTemporaryDirectory()
        let store = TerminalScrollbackStore(
            folder: folder.appending(path: "Scrollback", directoryHint: .isDirectory),
            maxFileBytes: SoakConfiguration.restoreMaxBytes
        )
        let origin = clock.now
        return Run(
            origin: origin, hosts: hosts, feeders: SoakFixture.Kind.allCases.map(SoakFeeder.init(kind:)),
            gaps: SoakGapRecorder(origin: origin), frames: SoakFrameDriver(hosts: hosts), store: store,
            storeFolder: folder, ids: hosts.map { _ in UUID() }
        )
    }

    private static func sample(_ run: Run) async throws -> SoakSample {
        let elapsed = clock.now - run.origin
        let footprint = TermPerfFootprint.bytes() ?? 0
        let gaps = run.gaps.takeInterval()
        let frames = run.frames.takeInterval()
        var streams: [SoakSample.Stream] = []
        for index in run.hosts.indices {
            let longest = frames.longestFrames.indices.contains(index) ? frames.longestFrames[index] : .zero
            try await streams.append(stream(run, index, longestFrame: longest))
        }
        return SoakSample(elapsed: elapsed, footprintBytes: footprint, gaps: gaps, frames: frames, streams: streams)
    }

    private static func stream(
        _ run: Run, _ index: Int, longestFrame: Duration
    ) async throws -> SoakSample.Stream {
        let session = run.hosts[index].session
        let start = clock.now
        let text = await session.scrollbackText(
            maxLines: SoakConfiguration.restoreMaxLines, maxBytes: SoakConfiguration.restoreMaxBytes
        )
        let build = clock.now - start
        var fileBytes = 0
        if !text.isEmpty {
            try await run.store.save(text, id: run.ids[index])
            fileBytes = try fileSize(run.storeFolder.appending(path: "Scrollback/\(run.ids[index].uuidString).txt"))
        }
        let scrollback = session.engine.withState { state in
            let scrollback = state.emulator.screen.scrollback
            return (scrollback.count, scrollback.lineCap, scrollback.byteCount, scrollback.byteCap)
        }
        return SoakSample.Stream(
            kind: run.feeders[index].kind, fedBytes: run.feeders[index].counters.bytes,
            scrollbackLines: scrollback.0, scrollbackLineCap: scrollback.1, scrollbackBytes: scrollback.2,
            scrollbackByteCap: scrollback.3, restoreTextBytes: text.utf8.count, restoreFileBytes: fileBytes,
            restoreBuild: build, longestFrame: longestFrame
        )
    }

    private static func fileSize(_ file: URL) throws -> Int {
        let attributes = try FileManager.default.attributesOfItem(atPath: file.path(percentEncoded: false))
        return (attributes[.size] as? NSNumber)?.intValue ?? 0
    }

    private static func expectBounded(_ sample: SoakSample) {
        for stream in sample.streams {
            let name = stream.kind.rawValue
            #expect(stream.scrollbackLines <= stream.scrollbackLineCap, "\(name): lines over the cap")
            #expect(stream.scrollbackBytes <= stream.scrollbackByteCap, "\(name): bytes over the cap")
            #expect(stream.restoreTextBytes <= SoakConfiguration.restoreMaxBytes, "\(name): restore text over the cap")
        }
    }

    /// Stops the feeders and waits for their threads, takes the last sample, then releases the sessions.
    private static func finish(_ run: Run, last: SoakSample) async throws {
        run.feeders.forEach { $0.stop() }
        while !run.feeders.allSatisfy(\.isFinished) {
            try await Task.sleep(for: SoakConfiguration.stopCheckInterval)
        }
        run.frames.stop()
        run.gaps.stop()
        let end = try await sample(run)
        SoakReport.sample(end)
        SoakReport.worstGaps(run.gaps.worst)
        for stream in last.streams {
            #expect(stream.fedBytes > 0, "\(stream.kind.rawValue): nothing was fed")
        }
        run.hosts.forEach { $0.close() }
        autoreleasepool {}
        try await Task.sleep(for: SoakConfiguration.drainPause)
        SoakReport.line("end", [
            ("minutes", SoakReport.format(TermPerfReport.seconds(clock.now - run.origin) / 60)),
            ("gaps-over-threshold", "\(run.gaps.totalOverThreshold)"),
            ("max-gap-ms", SoakReport.format(TermPerfReport.milliseconds(run.gaps.largest))),
            ("frames", "\(run.frames.totalFrames)"),
            ("longest-tick-ms", SoakReport.format(TermPerfReport.milliseconds(run.frames.longestTick))),
            ("released-footprint-mib", SoakReport.format(
                Double(TermPerfFootprint.bytes() ?? 0) / TermPerfReport.bytesPerMebibyte
            )),
        ])
        try? FileManager.default.removeItem(at: run.storeFolder) // test cleanup; a leftover temp folder is harmless
    }
}
