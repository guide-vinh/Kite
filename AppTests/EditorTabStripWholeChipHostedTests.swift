import AppKit
import CoreKit
@testable import Kite
import SwiftUI
import Testing

/// EDSTRIP (crossmode b6, run 48622643347, A3.script-2.png): after a relaunch both editor strips of a split showed a
/// cut chip ("ff", the diff tab's end) at their leading edge next to "»1". The overflowing strip shows whole chips at
/// rest: the band as it first appears (a relaunch) and after a selection, the selected chip whole and no chip cut at
/// either edge of the scroll viewport.
@MainActor
@Suite(.serialized)
struct EditorTabStripWholeChipHostedTests {
    private static let root = URL(filePath: "/project", directoryHint: .isDirectory)
    private static let names = ["alpha.swift", "beta.swift", "gamma.swift", "delta.swift", "epsilon.swift"]
    /// Band widths that leave room for part of one more chip after the whole ones (chips at 155 pt, 2 pt apart).
    nonisolated static let widths: [CGFloat] = [300, 430, 520, 610]
    private static let height: CGFloat = 120

    private func workspace() async -> WorkspaceViewModel {
        let fixture = WorkspaceFixture()
        let workspace = fixture.makeWorkspace(project: Self.root)
        for (index, name) in Self.names.enumerated() {
            let url = Self.root.appending(path: name, directoryHint: .notDirectory)
            fixture.textFiles.setText(
                "\(index)\n",
                at: url,
                fingerprint: FakeTextFileService.fingerprint(Int64(index + 1))
            )
            await workspace.editorTabs.open(url, mode: .permanent)
        }
        return workspace
    }

    private func host(_ workspace: WorkspaceViewModel, width: CGFloat) -> NSWindow {
        let band = EditorTabBarView(viewModel: workspace, height: Layout.editorTabBandHeight.base)
            .environment(\.locale, Locale(identifier: "en"))
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        return HostingWindowFactory.makeWindow(with: band, size: NSSize(width: width, height: Self.height))
    }

    /// The chips' frames in window coordinates, in strip order (each chip's hover probe, `HoverRecheckView`).
    private func chipFrames(in window: NSWindow) -> [NSRect] {
        FirstClickProbe.views(of: HoverRecheckView.self, under: window.contentView)
            .map { $0.convert($0.bounds, to: nil) }
            .sorted { $0.minX < $1.minX }
    }

    /// The scroll viewport's frame in window coordinates.
    private func viewport(in window: NSWindow) throws -> NSRect {
        let scroller = try #require(FirstClickProbe.view(of: NSScrollView.self, under: window.contentView))
        return scroller.convert(scroller.bounds, to: nil)
    }

    /// The chips cut at an edge of the viewport (partly shown), by index, and whether chip `selected` shows whole.
    private func check(_ window: NSWindow, selected: Int, _ note: String) throws {
        let chips = chipFrames(in: window)
        try #require(chips.count == Self.names.count, "one probe per chip: \(chips.count) \(note)")
        let viewport = try viewport(in: window)
        let tolerance = Layout.measureTolerance
        try #require(
            chips.contains { $0.maxX > viewport.maxX + tolerance || $0.minX < viewport.minX - tolerance },
            "the strip overflows \(note)"
        )
        let cut = chips.indices.filter { index in
            let chip = chips[index]
            let shown = min(chip.maxX, viewport.maxX) - max(chip.minX, viewport.minX)
            let whole = chip.minX >= viewport.minX - tolerance && chip.maxX <= viewport.maxX + tolerance
            return shown > tolerance && !whole
        }
        #expect(cut.isEmpty, "chips \(cut) cut at the viewport \(viewport.minX)...\(viewport.maxX) \(note)")
        let chosen = chips[selected]
        #expect(
            chosen.minX >= viewport.minX - tolerance && chosen.maxX <= viewport.maxX + tolerance,
            "the selected chip \(selected) shows whole \(note)"
        )
    }

    @Test(arguments: widths, [0, 2, 4])
    func theBandAsItAppearsShowsWholeChips(width: CGFloat, selected: Int) async throws {
        let workspace = await workspace()
        let tabs = workspace.editorTabs.tabs(in: .primary)
        await workspace.editorTabs.selectFromStrip(tabs[selected].id)
        let window = host(workspace, width: width) // As after a relaunch: the band's first layout.
        window.orderFront(nil)
        defer {
            window.close()
            workspace.close()
        }
        try await Task.sleep(for: SnapshotRenderer.settleTime)
        try check(window, selected: selected, "at \(width), first layout")
    }

    @Test(arguments: widths)
    func aSelectionScrollsToWholeChips(width: CGFloat) async throws {
        let workspace = await workspace()
        let window = host(workspace, width: width)
        window.orderFront(nil)
        defer {
            window.close()
            workspace.close()
        }
        try await Task.sleep(for: SnapshotRenderer.settleTime)
        let tabs = workspace.editorTabs.tabs(in: .primary)
        for selected in [0, 3, 1, 4, 2] {
            await workspace.editorTabs.selectFromStrip(tabs[selected].id)
            try await Task.sleep(for: SnapshotRenderer.settleTime)
            try check(window, selected: selected, "at \(width) after selecting \(selected)")
        }
    }
}
