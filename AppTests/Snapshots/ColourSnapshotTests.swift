import AppKit
import CoreKit
@testable import Kite
import SwiftUI
import Testing

/// Opt-in evidence for Fix round 3 (`KITE_SNAPSHOT_DIR`, files `r3-*.png`), light and dark: the folder icon decision
/// (accent symbol vs the real folder icon), a tree selected row with the accent fill (the row's own selected styling,
/// since the offscreen renderer cannot draw AppKit's selection material) and the segmented control at the 190 pt
/// minimum sidebar width in Vietnamese and English.
@MainActor
@Suite(.tags(.rendering), .runsRendering)
struct ColourSnapshotTests {
    private static let root = URL(filePath: "/Developer/Kite", directoryHint: .isDirectory)
    private static let panelSize = NSSize(width: 520, height: 230)
    private static let narrowSize = NSSize(width: Layout.sidebarMinWidth, height: 110)

    private static var sampleRows: [FileTreeRow] {
        let packages = root.appending(path: "Packages", directoryHint: .isDirectory)
        let coreKit = packages.appending(path: "CoreKit", directoryHint: .isDirectory)
        return [
            FileTreeRow(node: FileNodeFactory.folder("Packages", in: root), depth: 0, isExpanded: true),
            FileTreeRow(node: FileNodeFactory.folder("CoreKit", in: packages), depth: 1, isExpanded: true),
            FileTreeRow(node: FileNodeFactory.file("Package.swift", in: coreKit), depth: 2, isExpanded: false),
            FileTreeRow(node: FileNodeFactory.file("README.md", in: coreKit), depth: 2, isExpanded: false),
            FileTreeRow(node: FileNodeFactory.folder("GitKit", in: packages), depth: 1, isExpanded: false),
            FileTreeRow(node: FileNodeFactory.file("project.yml", in: root), depth: 0, isExpanded: false),
        ]
    }

    private func render(
        _ name: String,
        size: NSSize,
        in directory: URL,
        content: @escaping () -> some View
    ) async throws {
        for (appearanceName, appearance) in RenderMatrix(suite: Self.self).appearances() {
            let window = SnapshotRenderer.window(
                with: content().background { ShellGlassBackground() },
                appearance: appearance,
                size: size
            )
            try await SnapshotRenderer.render(window, name: name, appearance: appearanceName, in: directory)
            window.close()
        }
    }

    @Test(.enabled(if: SnapshotRenderer.isEnabled)) func treeSelectedRow() async throws {
        let directory = try #require(try SnapshotRenderer.outputDirectory())
        let rows = Self.sampleRows
        let selectedID = rows[2].id
        try await render("r3-tree-selected-row", size: NSSize(width: 260, height: 190), in: directory) {
            VStack(spacing: 0) {
                ForEach(rows) { row in
                    if row.id == selectedID {
                        FileTreeRowView(row: row) {}
                            .padding(.horizontal, Layout.spacingMedium.base)
                            .background(
                                Color(nsColor: .selectedContentBackgroundColor),
                                in: RoundedRectangle(cornerRadius: Layout.insetCornerRadius)
                            )
                            .environment(\.backgroundProminence, .increased)
                    } else {
                        FileTreeRowView(row: row) {}
                            .padding(.horizontal, Layout.spacingMedium.base)
                    }
                }
                Spacer(minLength: 0)
            }
            .padding(Layout.spacingMedium.base)
        }
    }

    /// The navigator (Files, Changes with its badge) at the narrowest sidebar.
    @Test(.enabled(if: SnapshotRenderer.isEnabled)) func navigatorAtMinimumWidth() async throws {
        let directory = try #require(try SnapshotRenderer.outputDirectory())
        try await render("r3-navigator-190", size: Self.narrowSize, in: directory) {
            VStack(spacing: 0) {
                SidebarNavigatorView(selection: .constant(.changes), changedFileCount: 9)
                Spacer(minLength: 0)
            }
        }
    }
}
