import AppKit
import IOSurface
import QuartzCore
import TerminalCore
@testable import TerminalKit
import Testing

/// Opt-in memory of the grid view's layer surfaces (brief T17-mem; `make perf-terminal`, `KITE_PERF_TESTS=1`):
/// views at 200 × 60 @2× with mixed styled content, displayed through AppKit's real cycle in a window that is never
/// shown (`TabbedRealCycleHost`). For each case, 3 runs: (a) the bytes of IOSurfaces the views' layers hold (stores
/// and spares) and (b) this process's `phys_footprint` growth since before the views were made. Numbers only.
/// Each case runs once unreported before its 3 runs. Serialized: the footprint is process-wide, so no other test of
/// the suite may run at the same time.
@MainActor
@Suite(.serialized)
struct TerminalLayerMemoryPerformanceTests {
    static let columns = 200
    static let rows = 60
    static let scale: CGFloat = 2
    static let tabs = 10
    static let seed: UInt64 = 0x7E87E8
    /// Updates before a single tab is measured (half edits, half one-line scrolls; brief: at least 20).
    static let warmUpUpdates = 24
    /// Updates each tab gets while selected in the 10-tab case, and after the window stops being visible.
    static let updatesPerTab = 4
    /// The row the edits rewrite (1-based, as in CUP).
    static let editedRow = 30
    /// The probe surface's fill.
    static let probeGray: CGFloat = 0.5

    @Test(.enabled(if: TermPerfReport.isEnabled, TermPerfReport.disabledComment))
    func oneVisibleTab() throws {
        try Self.measure("layer-memory-1-tab", tabs: 1) { host, content in
            Self.warmUp(host, tab: 0, content: &content)
        }
    }

    @Test(.enabled(if: TermPerfReport.isEnabled, TermPerfReport.disabledComment))
    func tenTabsOneVisible() throws {
        try Self.measure("layer-memory-10-tabs", tabs: Self.tabs) { host, content in
            for tab in 0 ..< Self.tabs {
                host.select(tab)
                host.displayCycle()
                Self.update(host, tab: tab, count: Self.updatesPerTab, content: &content)
            }
            host.select(0)
            host.displayCycle()
        }
    }

    /// The 1-tab case, then the window is covered (`occlusionState` without `.visible`, through the view's seam).
    @Test(.enabled(if: TermPerfReport.isEnabled, TermPerfReport.disabledComment))
    func windowOccluded() throws {
        try Self.measure("layer-memory-window-occluded", tabs: 1) { host, content in
            Self.warmUp(host, tab: 0, content: &content)
            host.views[0].isWindowVisible = { _ in false }
            NotificationCenter.default.post(name: NSWindow.didChangeOcclusionStateNotification, object: host.window)
            Self.update(host, tab: 0, count: Self.updatesPerTab, content: &content)
        }
    }

    /// The 1-tab case, then the window is miniaturised (through the view's seams).
    @Test(.enabled(if: TermPerfReport.isEnabled, TermPerfReport.disabledComment))
    func windowMinimised() throws {
        try Self.measure("layer-memory-window-minimised", tabs: 1) { host, content in
            Self.warmUp(host, tab: 0, content: &content)
            host.views[0].isWindowMiniaturized = { _ in true }
            host.views[0].isWindowVisible = { _ in false }
            NotificationCenter.default.post(name: NSWindow.didMiniaturizeNotification, object: host.window)
            Self.update(host, tab: 0, count: Self.updatesPerTab, content: &content)
        }
    }

    /// Whether IOSurface memory shows up in `phys_footprint`: one 200 × 60 @2× layer surface is made and every
    /// pixel written, then dropped; the footprint is read before, after writing and after dropping.
    @Test(.enabled(if: TermPerfReport.isEnabled, TermPerfReport.disabledComment))
    func surfaceFootprintProbe() throws {
        let host = try TabbedRealCycleHost(tabs: 1, columns: Self.columns, rows: Self.rows, scale: Self.scale)
        defer { host.close() }
        let format = try #require(host.views[0].layerBackingFormat())
        for run in 1 ... TermPerfReport.runs {
            let before = try #require(TermPerfFootprint.bytes())
            let (size, written) = try autoreleasepool { try Self.writeOneSurface(format) }
            let dropped = try #require(TermPerfFootprint.bytes())
            TermPerfReport.run("layer-memory-probe", run: run, [
                ("surface-mb", Self.mebibytes(Double(size))),
                ("footprint-after-write-mb", Self.delta(written, before)),
                ("footprint-after-drop-mb", Self.delta(dropped, before)),
            ])
            #expect(size > 0)
        }
    }

    /// Makes a layer surface of `format`, writes every pixel, reads the footprint, drops the surface; returns its
    /// allocation size and the footprint while it existed.
    private static func writeOneSurface(_ format: TerminalBackingFormat) throws -> (Int, UInt64) {
        let store = try #require(TerminalBackingStore(format: format))
        let surface = try #require(store.surface)
        store.lock()
        store.context.setFillColor(CGColor(gray: probeGray, alpha: 1))
        store.context.fill(CGRect(x: 0, y: 0, width: format.pixelWidth, height: format.pixelHeight))
        store.unlock()
        return try (IOSurfaceGetAllocSize(surface), #require(TermPerfFootprint.bytes()))
    }

    /// Runs `oneRun` 3 times (new views each time) and prints each run and the summaries.
    private static func measure(
        _ metric: String, tabs: Int, scenario: (TabbedRealCycleHost, inout RenderPerfContent) -> Void
    ) throws {
        var held: [Double] = [], footprints: [Double] = []
        // One run first that is not reported: it pays the process's one-time costs (fonts, caches, Core Animation)
        // and lets memory a previous test freed late go before the first baseline.
        _ = try autoreleasepool { try oneRun(tabs: tabs, scenario: scenario) }
        for run in 1 ... TermPerfReport.runs {
            // Autoreleased surfaces and layer contents go when the pool drains, before the next run's baseline.
            let result = try autoreleasepool { try oneRun(tabs: tabs, scenario: scenario) }
            CATransaction.flush()
            let closed = try #require(TermPerfFootprint.bytes())
            held.append(mebibytes(Double(result.heldBytes)))
            footprints.append(delta(result.after, result.before))
            TermPerfReport.run(metric, run: run, [
                ("held-mb", held[run - 1]), ("surfaces", Double(result.surfaces)),
                ("footprint-delta-mb", footprints[run - 1]), ("after-close-delta-mb", delta(closed, result.before)),
            ])
        }
        let note = "\(tabs) view(s) \(columns)x\(rows) @\(Int(scale))x, \(TermPerfReport.runs) runs"
        TermPerfReport.summary(metric + "-held", unit: "MiB", values: held, note: note)
        TermPerfReport.summary(metric + "-footprint-delta", unit: "MiB", values: footprints, note: note)
        let finite = footprints.allSatisfy(\.isFinite)
        #expect(finite)
    }

    /// New views with full screens, `scenario`, then the held bytes and surfaces and the footprint before and after.
    private static func oneRun(
        tabs: Int, scenario: (TabbedRealCycleHost, inout RenderPerfContent) -> Void
    ) throws -> (heldBytes: Int, surfaces: Int, before: UInt64, after: UInt64) {
        CATransaction.flush()
        let before = try #require(TermPerfFootprint.bytes())
        let host = try TabbedRealCycleHost(tabs: tabs, columns: columns, rows: rows, scale: scale)
        defer { host.close() }
        var content = RenderPerfContent(seed: seed, columns: columns)
        for tab in 0 ..< tabs {
            host.feed(tab, (0 ..< rows).map { _ in content.nextLine() }.joined(separator: "\r\n"))
        }
        host.select(0)
        scenario(host, &content)
        let after = try #require(TermPerfFootprint.bytes())
        let surfaces = host.views.reduce(0) { $0 + surfaceCount($1) }
        return (host.heldSurfaceBytes, surfaces, before, after)
    }

    /// At least `warmUpUpdates` updates of tab `tab`, each displayed.
    private static func warmUp(_ host: TabbedRealCycleHost, tab: Int, content: inout RenderPerfContent) {
        host.displayCycle()
        update(host, tab: tab, count: warmUpUpdates, content: &content)
    }

    /// `count` updates of tab `tab`, alternating a one-line scroll and an edit of `editedRow`, each displayed.
    private static func update(_ host: TabbedRealCycleHost, tab: Int, count: Int, content: inout RenderPerfContent) {
        for index in 0 ..< count {
            let line = content.nextLine()
            host.feed(tab, index.isMultiple(of: 2) ? "\r\n" + line : "\u{1B}7\u{1B}[\(editedRow);1H\(line)\u{1B}8")
            host.displayCycle()
        }
    }

    private static func surfaceCount(_ view: TerminalGridView) -> Int {
        ([view.layerBacking.store] + view.layerBacking.spares).count { $0?.surface != nil }
    }

    private static func mebibytes(_ bytes: Double) -> Double {
        bytes / TermPerfReport.bytesPerMebibyte
    }

    /// `after - before` in MiB (negative when the footprint shrank).
    private static func delta(_ after: UInt64, _ before: UInt64) -> Double {
        mebibytes(Double(after) - Double(before))
    }
}
