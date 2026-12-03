import AppKit
@testable import Kite
import SwiftUI
import Testing

/// Opt-in evidence (`KITE_SNAPSHOT_DIR`, files `f-selection-*`): is the black selected row in offscreen renders a
/// Kite bug or a render artifact? Renders the Kite tree's selection and, as the control, a plain sidebar `List` with no
/// Kite code and no material; then the Kite tree again with the row's selection `NSVisualEffectView`s hidden. Writes
/// the selected row's view hierarchy to `f-selection-probe.txt`.
@MainActor
@Suite(.tags(.rendering), .runsRendering, .serialized)
struct SelectionSnapshotTests {
    private static let listSize = NSSize(width: 260, height: 200)

    private func views(in view: NSView) -> [NSView] {
        [view] + view.subviews.flatMap(views(in:))
    }

    private func selectedRow(in window: NSWindow) throws -> NSTableRowView {
        let contentView = try #require(window.contentView)
        let table = try #require(views(in: contentView).compactMap { $0 as? NSTableView }.first { $0.selectedRow >= 0 })
        return try #require(table.rowView(atRow: table.selectedRow, makeIfNecessary: false))
    }

    private func describe(_ row: NSTableRowView, _ label: String) -> String {
        let effects = views(in: row).compactMap { $0 as? NSVisualEffectView }
        let materials = effects.map { "material=\($0.material.rawValue) state=\($0.state.rawValue)" }
        return "\(label): style=\(row.selectionHighlightStyle.rawValue) selected=\(row.isSelected) "
            + "emphasized=\(row.isEmphasized) subviews=\(row.subviews.map { String(describing: type(of: $0)) }) "
            + "selectionEffectViews=\(materials)\n"
    }

    @Test func kiteTreeSelectionVersusPlainList() async throws {
        guard let directory = try SnapshotRenderer.outputDirectory() else {
            return // Opt-in only.
        }
        var probe = ""
        for (appearanceName, appearance) in RenderMatrix(suite: Self.self).appearances() {
            let project = SnapshotProject(gitResult: .failure(.notARepository), sessions: [FakeTerminalSession()])
            let workspace = try #require(await project.open())
            let window = SnapshotRenderer.window(
                with: ProjectWindowContent(viewModel: workspace),
                appearance: appearance
            )
            _ = await Poll.until { workspace.tree.isRootLoaded }
            await workspace.select(SnapshotProject.selectedFile).value
            try await Task.sleep(for: SnapshotRenderer.settleTime)
            let row = try selectedRow(in: window)
            probe += describe(row, "kite-tree-\(appearanceName)")
            try await SnapshotRenderer.render(
                window,
                name: "f-selection-tree",
                appearance: appearanceName,
                in: directory
            )
            for effect in views(in: row).compactMap({ $0 as? NSVisualEffectView }) {
                effect.isHidden = true
            }
            try await SnapshotRenderer.render(
                window, name: "f-selection-tree-material-hidden", appearance: appearanceName, in: directory
            )
            await project.close()
            window.close()

            let control = SnapshotRenderer.window(
                with: PlainSidebarList(), appearance: appearance, size: Self.listSize
            )
            try await Task.sleep(for: SnapshotRenderer.settleTime)
            try probe += describe(selectedRow(in: control), "plain-list-\(appearanceName)")
            try await SnapshotRenderer.render(
                control, name: "f-selection-plain-list", appearance: appearanceName, in: directory
            )
            control.close()
        }
        try probe.write(to: directory.appending(path: "f-selection-probe.txt"), atomically: true, encoding: .utf8)
    }
}

/// The control: a stock SwiftUI sidebar `List` with a selection, no Kite views, no material.
private struct PlainSidebarList: View {
    @State private var selection: Int? = 2

    var body: some View {
        List(selection: $selection) {
            ForEach(0 ..< 6, id: \.self) { Text(verbatim: "Row \($0)").tag($0) }
        }
        .listStyle(.sidebar)
    }
}
