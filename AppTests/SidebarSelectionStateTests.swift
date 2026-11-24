import AppKit
import CoreKit
@testable import Kite
import SwiftUI
import Testing

/// The file tree's selection is AppKit's own: nothing in the app turns the highlight off or keeps the list from
/// becoming first responder. Kite Sky draws its selection fill (`SelectionBackgroundView`) as the row background,
/// which AppKit layers above the native selection view, so the native fill is covered, not disabled. Offscreen
/// renders cannot draw the selection material (see the report), so this checks the state AppKit draws from.
/// Emphasis itself needs a window that is really key, which a test host cannot always get (locked screen, inactive
/// app): that part is the opt-in probe below, with a plain `List` as the control.
@MainActor
@Suite(.serialized) // The probes need the one key window.
struct SidebarSelectionStateTests {
    private func tableViews(in view: NSView) -> [NSTableView] {
        let own = (view as? NSTableView).map { [$0] } ?? []
        return own + view.subviews.flatMap(tableViews(in:))
    }

    /// Opens the sample workspace with `project.yml` selected; returns the window and the tree's table.
    private func openTree(_ project: SnapshotProject) async throws -> (NSWindow, NSTableView) {
        let workspace = try #require(await project.open())
        let window = HostingWindowFactory.makeWindow(
            with: ProjectWindowContent(viewModel: workspace),
            size: SnapshotRenderer.windowSize,
            appearance: .aqua,
            appearsKey: true
        )
        _ = await Poll.until { workspace.tree.isRootLoaded }
        await workspace.select(SnapshotProject.selectedFile).value
        try await Task.sleep(for: SnapshotRenderer.settleTime)
        let contentView = try #require(window.contentView)
        let table = try #require(tableViews(in: contentView).first { $0.selectedRow >= 0 })
        return (window, table)
    }

    @Test func treeSelectionUsesTheNativeHighlightAndCanTakeFocus() async throws {
        let project = SnapshotProject(gitResult: .failure(.notARepository), sessions: [FakeTerminalSession()])
        let (window, table) = try await openTree(project)
        defer { window.close() }
        #expect(table.selectionHighlightStyle != .none)
        #expect(table.acceptsFirstResponder)
        #expect(window.makeFirstResponder(table))
        #expect(window.firstResponder === table)
        let row = try #require(table.rowView(atRow: table.selectedRow, makeIfNecessary: false))
        #expect(row.isSelected)
        #expect(row.selectionHighlightStyle != .none)
        // The Kite fill (a hosting view) sits above the native selection material.
        let native = try #require(row.subviews.firstIndex { $0 is NSVisualEffectView })
        let kiteFill = try #require(row.subviews
            .firstIndex { String(describing: type(of: $0)).hasPrefix("NSHostingView") })
        #expect(kiteFill > native)
        await project.close()
    }

    /// Opt-in (`KITE_SNAPSHOT_DIR`): in a really key window, the focused tree's selected row is emphasized and the
    /// unfocused one is not, like a plain sidebar `List`. Without a key window it only records the result.
    @Test func focusedSelectionIsEmphasizedLikeAPlainList() async throws {
        // Opt-in only: it activates the app and makes windows key, so it stays out of `make test`'s audit mode.
        guard SnapshotRenderer.isRendering, let directory = try SnapshotRenderer.outputDirectory() else {
            return
        }
        let project = SnapshotProject(gitResult: .failure(.notARepository), sessions: [FakeTerminalSession()])
        let (window, table) = try await openTree(project)
        defer { window.close() }
        NSApp.activate(ignoringOtherApps: true)
        window.makeKeyAndOrderFront(nil)
        #expect(window.makeFirstResponder(table))
        try await Task.sleep(for: SnapshotRenderer.settleTime)
        let row = try #require(table.rowView(atRow: table.selectedRow, makeIfNecessary: false))
        let isKey = NSApp.keyWindow === window
        let focused = row.isEmphasized
        #expect(window.makeFirstResponder(nil))
        try await Task.sleep(for: SnapshotRenderer.settleTime)
        let unfocused = row.isEmphasized
        if isKey {
            #expect(focused)
            #expect(!unfocused)
        }
        await project.close()
        let control = try await plainListEmphasis()
        let text = "key=\(isKey) kiteFocused=\(focused) kiteUnfocused=\(unfocused) "
            + "plainControlFocused=\(control.map(String.init) ?? "no key window")\n"
        try text.write(to: directory.appending(path: "e-selection-probe.txt"), atomically: true, encoding: .utf8)
    }

    /// Emphasis of a plain sidebar `List`'s selected row while focused in a key window, or `nil` without one.
    private func plainListEmphasis() async throws -> Bool? {
        let window = HostingWindowFactory.makeWindow(
            with: PlainSelectionList(), size: NSSize(width: 300, height: 300), appearance: .aqua, appearsKey: true
        )
        defer { window.close() }
        NSApp.activate(ignoringOtherApps: true)
        window.makeKeyAndOrderFront(nil)
        try await Task.sleep(for: SnapshotRenderer.settleTime)
        let contentView = try #require(window.contentView)
        let table = try #require(tableViews(in: contentView).first)
        _ = window.makeFirstResponder(table)
        try await Task.sleep(for: SnapshotRenderer.settleTime)
        guard NSApp.keyWindow === window else {
            return nil
        }
        return table.rowView(atRow: table.selectedRow, makeIfNecessary: false)?.isEmphasized
    }
}

private struct PlainSelectionList: View {
    @State private var selection: Int? = 2

    var body: some View {
        List(selection: $selection) {
            ForEach(0 ..< 5, id: \.self) { Text(verbatim: "Row \($0)").tag($0) }
        }
        .listStyle(.sidebar)
    }
}
