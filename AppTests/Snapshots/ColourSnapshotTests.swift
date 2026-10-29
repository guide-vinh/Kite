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
        for (appearanceName, appearance) in SnapshotRenderer.appearances {
            let window = SnapshotRenderer.window(
                with: content().background { MaterialBackground(material: Palette.sidebarMaterial) },
                appearance: appearance,
                size: size
            )
            try await SnapshotRenderer.render(window, name: name, appearance: appearanceName, in: directory)
            window.close()
        }
    }

    private func loadedStore(for rows: [FileTreeRow], extra: [FileIconKey] = []) async -> FileIconStore {
        let store = FileIconStore(provider: WorkspaceFileIconProvider())
        for row in rows {
            let source = FileIconSource.treeItem(
                url: row.node.url, isDirectory: row.node.isDirectory,
                isPackage: row.node.isPackage, isSymlink: row.node.isSymlink
            )
            if case let .icon(key) = source {
                await store.load(key)
            }
        }
        for key in extra {
            await store.load(key)
        }
        return store
    }

    @Test func folderIconOptions() async throws {
        guard let directory = try SnapshotRenderer.outputDirectory() else {
            return // Opt-in only.
        }
        let realFolder = FileIconKey.path(FileManager.default.temporaryDirectory.path(percentEncoded: false))
        let rows = Self.sampleRows
        let store = await loadedStore(for: rows, extra: [realFolder])
        try await render("r3-folder-icons", size: Self.panelSize, in: directory) {
            HStack(alignment: .top, spacing: Layout.spacingXXLarge) {
                FolderIconColumn(caption: "A — accent symbol (chosen)", rows: rows, store: store, realFolder: nil)
                FolderIconColumn(caption: "B — real folder icon", rows: rows, store: store, realFolder: realFolder)
            }
            .padding(Layout.spacingLarge)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        }
    }

    @Test func treeSelectedRow() async throws {
        guard let directory = try SnapshotRenderer.outputDirectory() else {
            return // Opt-in only.
        }
        let rows = Self.sampleRows
        let selectedID = rows[2].id
        let store = await loadedStore(for: rows)
        try await render("r3-tree-selected-row", size: NSSize(width: 260, height: 190), in: directory) {
            VStack(spacing: 0) {
                ForEach(rows) { row in
                    if row.id == selectedID {
                        FileTreeRowView(row: row, icons: store) {}
                            .padding(.horizontal, Layout.spacingMedium)
                            .background(
                                Color(nsColor: .selectedContentBackgroundColor),
                                in: RoundedRectangle(cornerRadius: Layout.insetCornerRadius)
                            )
                            .environment(\.backgroundProminence, .increased)
                    } else {
                        FileTreeRowView(row: row, icons: store) {}
                            .padding(.horizontal, Layout.spacingMedium)
                    }
                }
                Spacer(minLength: 0)
            }
            .padding(Layout.spacingMedium)
        }
    }

    @Test func segmentedControlAtMinimumWidth() async throws {
        guard let directory = try SnapshotRenderer.outputDirectory() else {
            return // Opt-in only.
        }
        for language in ["vi", "en"] {
            let bundle = try LocalizationBundle.bundle(for: language)
            let locale = Locale(identifier: language)
            let files = String(localized: "sidebar.tab.files", table: "Workspace", bundle: bundle, locale: locale)
            let changes = ChangesTabTitle.text(count: 9, bundle: bundle, locale: locale)
            try await render("r3-segmented-190-\(language)", size: Self.narrowSize, in: directory) {
                VStack(spacing: 0) {
                    SidebarTabPicker(selection: .constant(.changes), filesTitle: files, changesTitle: changes)
                    Spacer(minLength: 0)
                }
            }
        }
    }
}
