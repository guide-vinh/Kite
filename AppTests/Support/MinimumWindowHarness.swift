import AppKit
import CoreKit
@testable import Kite
import SwiftUI
import Testing

/// The real project window (`ProjectWindowContent`, fakes only) at the minimum window size
/// (`Layout.windowMinWidth` × `Layout.windowMinHeight`), drawn with one sidebar text size and a stored bottom panel
/// height, for the layout checks of the main column's top row and banners. With `railExpanded` the rail starts expanded
/// and the window is the expanded rail's minimum width (`ProjectRailViewModel.windowMinWidth`, 800 pt). Frames are in
/// window coordinates.
@MainActor
struct MinimumWindowHarness {
    /// A run of consecutive pixel rows of the main column with the same dominant colour: `top` is its distance from
    /// the window's top edge, both in points.
    struct RowRun: Equatable {
        var top: CGFloat
        var height: CGFloat
    }

    static let size = NSSize(width: Layout.windowMinWidth.base, height: Layout.windowMinHeight.base)
    static let swiftFile = SnapshotProject.root.appending(path: "Sample.swift", directoryHint: .notDirectory)
    /// Horizontal distance between two sampled pixels of a row.
    private static let sampleStep: CGFloat = 4

    let project: SnapshotProject
    let workspace: WorkspaceViewModel
    let window: NSWindow
    /// The project rail drawn on the sidebar column's leading side (brief 28: the minimum window includes it).
    let rail: ProjectRailFixture

    /// `bottomPanelHeight` is stored before the project opens (`nil`: nothing stored, the default height), and so are
    /// the sidebar's and the terminal's shown state (tool windows).
    static func make(
        textSize: SidebarTextSize,
        bottomPanelHeight: Double?,
        sidebarVisible: Bool = true,
        terminalVisible: Bool = true,
        railExpanded: Bool = false
    ) async throws -> MinimumWindowHarness {
        let size = Int64(EditorSnapshotSample.swiftSource.utf8.count)
        let project = SnapshotProject(
            gitResult: .success(GitStatusFactory.status(root: SnapshotProject.root)),
            extraInfos: [swiftFile: FileInfo(url: swiftFile, isDirectory: false, size: size, modificationDate: nil)]
        )
        if let bottomPanelHeight {
            project.fixture.store.set(bottomPanelHeight, for: AppSettings.bottomPanelHeight) // Read at open.
        }
        project.fixture.store.set(sidebarVisible, for: AppSettings.sidebarVisible)
        project.fixture.store.set(terminalVisible, for: AppSettings.terminalVisible)
        let workspace = try #require(await project.open())
        let railSettings = FakeSettingsStore()
        railSettings.set(railExpanded, for: AppSettings.projectRailIsExpanded) // Read when the rail is built.
        let rail = ProjectRailFixture(settings: railSettings)
        let content = ProjectWindowContent(viewModel: workspace)
            .environment(\.sidebarTypography, SidebarTypography.tokens(for: textSize))
            .environment(\.projectRail, rail.rail)
        let windowSize = NSSize(width: rail.rail.windowMinWidth(at: .medium), height: Self.size.height)
        let window = SnapshotRenderer.window(with: content, appearance: .aqua, size: windowSize)
        return MinimumWindowHarness(project: project, workspace: workspace, window: window, rail: rail)
    }

    func close() async {
        rail.stop()
        await project.close()
        window.close()
    }

    /// The window's content bounds (the whole window: the content runs under the title bar).
    var contentBounds: NSRect {
        guard let contentView = window.contentView else {
            return .zero
        }
        return contentView.convert(contentView.bounds, to: nil)
    }

    /// The editor tab strip: the union of its AppKit parts in the main column's top row (each tab's middle-click
    /// catcher, the strip's window-drag view); `nil` while there is none.
    func tabStripFrame() -> NSRect? {
        let catchers = frames { $0 is MiddleClickCatcherView }
        guard let firstTab = catchers.map(\.minX).min() else {
            return nil
        }
        let drags = frames { $0 is WindowDragView }.filter { $0.minX >= firstTab }
        return (catchers + drags).reduce(NSRect.null) { $0.union($1) }
    }

    /// The AppKit text view SwiftUI draws selectable `text` in (the error banner's message), `nil` when not shown.
    func selectableTextFrame(_ text: String) -> NSRect? {
        frames { $0.accessibilityValue() as? String == text }.first
    }

    /// The runs of rows of the column `columnX` (window x range), from `top` points below the window's top edge to the
    /// bottom: each pixel row's dominant colour (the most frequent of samples every `sampleStep` pt, so text and
    /// buttons covering less than half a row do not count) decides which run it belongs to.
    func rowRuns(columnX: ClosedRange<CGFloat>, from top: CGFloat) -> [RowRun] {
        window.layoutIfNeeded()
        window.displayIfNeeded()
        guard let view = window.contentView, let bitmap = view.bitmapImageRepForCachingDisplay(in: view.bounds) else {
            return []
        }
        view.cacheDisplay(in: view.bounds, to: bitmap)
        let scale = CGFloat(bitmap.pixelsWide) / max(view.bounds.width, 1)
        var runs: [(color: UInt32, run: RowRun)] = []
        for row in max(0, Int(top * scale)) ..< bitmap.pixelsHigh {
            let color = dominantColor(in: bitmap, row: row, columnX: columnX, scale: scale)
            if let last = runs.last, last.color == color {
                runs[runs.count - 1].run.height += 1 / scale
            } else {
                runs.append((color, RowRun(top: CGFloat(row) / scale, height: 1 / scale)))
            }
        }
        return runs.map(\.run)
    }

    private func dominantColor(
        in bitmap: NSBitmapImageRep, row: Int, columnX: ClosedRange<CGFloat>, scale: CGFloat
    ) -> UInt32 {
        var counts: [UInt32: Int] = [:]
        for x in stride(from: columnX.lowerBound, to: columnX.upperBound, by: Self.sampleStep) {
            var pixel = [Int](repeating: 0, count: 4)
            bitmap.getPixel(&pixel, atX: Int(x * scale), y: row)
            counts[UInt32(pixel[0] << 16 | pixel[1] << 8 | pixel[2]), default: 0] += 1
        }
        return counts.max { $0.value < $1.value }?.key ?? 0
    }

    /// The window-coordinate frames of the visible views matching `predicate`.
    private func frames(where predicate: (NSView) -> Bool) -> [NSRect] {
        var found: [NSRect] = []
        var pending = window.contentView.map { [$0] } ?? []
        while !pending.isEmpty {
            let view = pending.removeFirst()
            if !view.isHiddenOrHasHiddenAncestor, predicate(view) {
                found.append(view.convert(view.bounds, to: nil))
            }
            pending += view.subviews
        }
        return found
    }
}
