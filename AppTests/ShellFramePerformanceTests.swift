import AppKit
import CoreKit
@testable import Kite
import SwiftUI
import Testing

/// Opt-in frame-time evidence (`make perf-frames`, `KITE_PERF_TESTS=1`; not part of `make test`), brief 27 round 2:
/// the full project window (rail, sidebar, editor with a long Swift file, a real terminal view of each engine,
/// TE-MIG-03) on screen in the test host, Kite Sky light. Two scenarios, 3 runs each, `framesPerRun` display refreshes
/// per run:
/// - editor scroll: the editor's clip view moves `scrollStep` pt per refresh (wrapping at the end);
/// - terminal stream: `linesPerFrame` coloured lines are fed into the real terminal view per refresh, the way each
///   engine gets output in the app (brief KX-06): Kite's engine on a serial queue off the main thread, as
///   `KiteOutputPump` feeds it from the PTY reader, SwiftTerm on the main thread, as its `LocalProcess` does
///   (`SampleTerminalOutput.feedAsOutput`).
/// Per run it prints the mean and maximum refresh interval, the mean and maximum main-thread work per frame
/// (`FrameTimeRecorder`) and the window server's CPU seconds; then min / median / max of the per-run means, and over
/// every frame the median / p99 of the work and of the main thread's CPU time per refresh. Compare the engines by the
/// CPU time per refresh, not by the work: the work counts only the recorder's own step and forced commit, while
/// SwiftTerm draws later (its `queuePendingDisplay` timer, then AppKit's next commit) and Kite draws on its own
/// display link, which may fire before or after the recorder's in the same refresh. The CPU time from one refresh to
/// the next counts all of it, for either engine.
/// A third test measures idle CPU (the test host's own CPU time and the window server's over `idleWindow`, after
/// `idleSettle`), because the Release bench app of `make perf-memory` is blocked by Gatekeeper on this machine
/// (`docs/slp/reports/26-benchmark.md`). Fakes only; no input is sent anywhere.
@MainActor
@Suite(.serialized)
struct ShellFramePerformanceTests {
    nonisolated static let isEnabled = ProcessInfo.processInfo.environment["KITE_PERF_TESTS"] != nil
    private static let runs = 3
    private static let framesPerRun = 240
    private static let scrollStep: CGFloat = 12
    private static let linesPerFrame = 4
    private static let sampleRepeats = 120
    private static let idleSettle: Duration = .seconds(10)
    private static let idleWindow: Duration = .seconds(30)
    private static let percent = 100.0
    /// The percentile printed over every frame of a scenario's runs (KX-01).
    private static let tailPercentile = 0.99
    private static let medianPercentile = 0.5
    private static let microsecondsPerSecond = 1_000_000.0
    private static let app = SnapshotProject.root.appending(path: "App", directoryHint: .isDirectory)
    private static let swiftFile = app.appending(path: "LongCounter.swift", directoryHint: .notDirectory)

    private struct Bench {
        let window: NSWindow
        let project: SnapshotProject
        let rail: ProjectRailFixture
        let output: SampleTerminalOutput
    }

    @Test(.enabled(if: isEnabled, "set KITE_PERF_TESTS=1 to run"), arguments: TerminalEngineChoice.allCases)
    func editorScrollFrameTime(engine: TerminalEngineChoice) async throws {
        let bench = try await openBench(engine: engine)
        let scrollView = try #require(Self.editorScrollView(in: bench.window.contentView))
        try await measure("editor scroll \(engine)", bench: bench) { frame in
            Self.scroll(scrollView, frame: frame)
        }
        await close(bench)
    }

    @Test(.enabled(if: isEnabled, "set KITE_PERF_TESTS=1 to run"), arguments: TerminalEngineChoice.allCases)
    func terminalStreamFrameTime(engine: TerminalEngineChoice) async throws {
        let bench = try await openBench(engine: engine)
        let terminal = try #require(bench.output.realSessions.first)
        try await measure("terminal stream \(engine)", bench: bench) { frame in
            bench.output.feedAsOutput(Self.streamChunk(frame), into: terminal)
        }
        await close(bench)
    }

    /// Idle CPU of the test host with the window open: settle `idleSettle`, then CPU time over `idleWindow`.
    @Test(.enabled(if: isEnabled, "set KITE_PERF_TESTS=1 to run"), arguments: TerminalEngineChoice.allCases)
    func idleCPU(engine: TerminalEngineChoice) async throws {
        var appPercents: [Double] = [], serverPercents: [Double] = []
        for run in 1 ... Self.runs {
            let bench = try await openBench(engine: engine)
            try await Task.sleep(for: Self.idleSettle)
            let appBefore = Self.processCPUSeconds(), serverBefore = WindowServerCPU.seconds()
            try await Task.sleep(for: Self.idleWindow)
            let appAfter = Self.processCPUSeconds(), serverAfter = WindowServerCPU.seconds()
            let seconds = Double(Self.idleWindow.components.seconds)
            let app = (appAfter - appBefore) / seconds * Self.percent
            var server = -1.0 // -1: the window server's CPU time could not be read.
            if let serverBefore, let serverAfter {
                server = (serverAfter - serverBefore) / seconds * Self.percent
            }
            appPercents.append(app)
            serverPercents.append(server)
            print(String(
                format: "KITE-FRAMES idle %@ run %d: app CPU %.2f %%; WindowServer CPU %.2f %%",
                engine.rawValue, run, app, server
            ))
            await close(bench)
        }
        print("KITE-FRAMES idle \(engine) app CPU (%): \(Self.spread(appPercents))")
        print("KITE-FRAMES idle \(engine) WindowServer CPU (%): \(Self.spread(serverPercents))")
    }

    /// User + system CPU seconds of this process.
    private static func processCPUSeconds() -> Double {
        var usage = rusage()
        getrusage(RUSAGE_SELF, &usage)
        let time = { (value: timeval) in Double(value.tv_sec) + Double(value.tv_usec) / microsecondsPerSecond }
        return time(usage.ru_utime) + time(usage.ru_stime)
    }

    private func measure(
        _ name: String,
        bench: Bench,
        step: @escaping @MainActor (Int) -> Void
    ) async throws {
        var intervalMeans: [Double] = [], workMeans: [Double] = []
        var allIntervals: [Double] = [], allWork: [Double] = [], allCPU: [Double] = []
        for run in 1 ... Self.runs {
            let serverBefore = WindowServerCPU.seconds()
            let samples = await FrameTimeRecorder(window: bench.window, frames: Self.framesPerRun, step: step).run()
            let serverAfter = WindowServerCPU.seconds()
            let interval = Self.mean(samples.intervals), work = Self.mean(samples.work)
            intervalMeans.append(interval)
            workMeans.append(work)
            allIntervals += samples.intervals
            allWork += samples.work
            allCPU += samples.mainThreadCPU
            var server = -1.0 // -1: the window server's CPU time could not be read.
            if let serverBefore, let serverAfter {
                server = serverAfter - serverBefore
            }
            print(String(
                format: "KITE-FRAMES %@ run %d: interval mean %.2f ms max %.2f ms; work mean %.2f ms max %.2f ms;"
                    + " WindowServer CPU %.2f s",
                name, run, interval, samples.intervals.max() ?? 0, work, samples.work.max() ?? 0, server
            ))
            #expect(samples.work.count == Self.framesPerRun)
        }
        print("KITE-FRAMES \(name) interval mean (ms): \(Self.spread(intervalMeans))")
        print("KITE-FRAMES \(name) work mean (ms): \(Self.spread(workMeans))")
        print(String(
            format: "KITE-FRAMES %@ all frames (ms): interval median %.2f p99 %.2f; work median %.2f p99 %.2f; n %d",
            name,
            Self.percentile(allIntervals, Self.medianPercentile),
            Self.percentile(allIntervals, Self.tailPercentile),
            Self.percentile(allWork, Self.medianPercentile),
            Self.percentile(allWork, Self.tailPercentile),
            allWork.count
        ))
        print(String(
            format: "KITE-FRAMES %@ main-thread CPU per refresh (ms): median %.2f p99 %.2f mean %.2f; n %d",
            name,
            Self.percentile(allCPU, Self.medianPercentile),
            Self.percentile(allCPU, Self.tailPercentile),
            Self.mean(allCPU),
            allCPU.count
        ))
    }

    /// The nearest-rank `fraction` percentile of `values` (0 when empty).
    private static func percentile(_ values: [Double], _ fraction: Double) -> Double {
        let sorted = values.sorted()
        guard !sorted.isEmpty else {
            return 0
        }
        let rank = Int((fraction * Double(sorted.count)).rounded(.up))
        return sorted[min(max(rank, 1), sorted.count) - 1]
    }

    private func openBench(engine: TerminalEngineChoice) async throws -> Bench {
        let output = SampleTerminalOutput(engine: engine)
        let source = String(repeating: EditorSnapshotSample.swiftSource + "\n", count: Self.sampleRepeats)
        let infos = [Self.swiftFile: FileInfo(
            url: Self.swiftFile, isDirectory: false, size: Int64(source.utf8.count), modificationDate: nil
        )]
        let project = SnapshotProject(
            gitResult: .success(GitStatusFactory.status(root: SnapshotProject.root)),
            sessions: output.sessions(titles: ["claude — Kite"]),
            extraInfos: infos
        )
        project.fixture.store.set(ThemeID.kiteSky, for: AppSettings.appTheme)
        await project.fixture.lister.setChildren(
            [FileNodeFactory.file(Self.swiftFile.lastPathComponent, in: Self.app)], of: Self.app
        )
        let workspace = try #require(await project.open())
        let rail = ProjectRailFixture()
        await rail.pollOnce()
        let palette = Palette(theme: .kiteSky)
        let content = ProjectWindowContent(viewModel: workspace)
            .environment(\.projectRail, rail.rail)
            .environment(\.palette, palette)
            .tint(palette.accent)
        let window = SnapshotRenderer.window(with: content, appearance: .aqua)
        window.orderFrontRegardless()
        await SnapshotSessions.openTabs(1, in: workspace.terminal)
        await project.expandPackages(in: workspace)
        project.fixture.textFiles.setText(source, at: Self.swiftFile, fingerprint: FakeTextFileService.fingerprint(1))
        await workspace.select(Self.swiftFile).value
        try await Task.sleep(for: SnapshotRenderer.settleTime)
        output.feedSample()
        return Bench(window: window, project: project, rail: rail, output: output)
    }

    private func close(_ bench: Bench) async {
        bench.rail.stop()
        await bench.project.close()
        bench.window.close()
    }

    /// The editor's scroll view: the first scroll view in the window whose document is a text view.
    private static func editorScrollView(in view: NSView?) -> NSScrollView? {
        guard let view else {
            return nil
        }
        if let scrollView = view as? NSScrollView, scrollView.documentView is NSTextView {
            return scrollView
        }
        for subview in view.subviews {
            if let found = editorScrollView(in: subview) {
                return found
            }
        }
        return nil
    }

    private static func scroll(_ scrollView: NSScrollView, frame: Int) {
        let documentHeight = scrollView.documentView?.frame.height ?? 0
        let range = max(1, documentHeight - scrollView.contentView.bounds.height)
        let offset = (CGFloat(frame) * scrollStep).truncatingRemainder(dividingBy: range)
        scrollView.contentView.scroll(to: NSPoint(x: 0, y: offset))
        scrollView.reflectScrolledClipView(scrollView.contentView)
    }

    /// `linesPerFrame` lines like a build log: a coloured status, a path and a counter.
    private static func streamChunk(_ frame: Int) -> String {
        (0 ..< linesPerFrame).map { line in
            let colour = 31 + (frame + line) % 6
            return "\u{1B}[\(colour)m●\u{1B}[0m Compiling Packages/EditorKit/Sources/EditorKit/File\(line).swift"
                + " \u{1B}[2m(\(frame * linesPerFrame + line))\u{1B}[0m"
        }.joined(separator: "\r\n") + "\r\n"
    }

    private static func mean(_ values: [Double]) -> Double {
        values.isEmpty ? 0 : values.reduce(0, +) / Double(values.count)
    }

    private static func spread(_ values: [Double]) -> String {
        let sorted = values.sorted()
        guard let low = sorted.first, let high = sorted.last else {
            return "no values"
        }
        return String(format: "min %.2f median %.2f max %.2f", low, sorted[sorted.count / 2], high)
    }
}
