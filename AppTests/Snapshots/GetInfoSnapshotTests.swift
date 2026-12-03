import AppKit
import CoreKit
@testable import Kite
import SwiftUI
import Testing

/// Opt-in evidence (`KITE_SNAPSHOT_DIR`, files `f-getinfo-long-name-*`): the Get Info block with a long file name and a
/// long path at a wide and a narrow main area. The name must use the block's width, wrap to at most
/// `Limits.detailTitleMaxLines` lines and only then tail-truncate; the path wraps. The file lies under an injected home
/// directory and goes through `FileDetail`, so the render shows the real `~` abbreviation.
@MainActor
struct GetInfoSnapshotTests {
    private static let widths: [(name: String, width: CGFloat)] = [("wide", 900), ("narrow", 460)]
    private static let height: CGFloat = 340
    private static let name = "ProjectCloseCommandRouterAndWorkspaceWindowLifecycleCoordinatorTests+Helpers.swift"
    /// The injected home directory (not the developer's): the path below it renders as `~/…`.
    private static let home = URL(filePath: "/home/snapshot", directoryHint: .isDirectory)
    private static let file = home.appending(
        path: "Developer/Kite/AppTests/Support/Very/Deep/Folder/Structure/For/Wrapping/" + name,
        directoryHint: .notDirectory
    )
    private static let fileSize: Int64 = 18432

    private static var detail: FileDetail {
        let info = FileInfo(url: file, isDirectory: false, size: fileSize, modificationDate: nil)
        return FileDetail(info: info, locale: Locale(identifier: "en_US"), home: home)
    }

    @Test func pathIsAbbreviatedUnderTheInjectedHome() {
        #expect(Self.detail.path.hasPrefix("~/Developer/Kite/"))
    }

    @Test(.tags(.rendering), .runsRendering, .enabled(if: SnapshotRenderer.isEnabled))
    func longNameAndPath() async throws {
        let directory = try #require(try SnapshotRenderer.outputDirectory())
        let store = FileIconStore(provider: WorkspaceFileIconProvider())
        let key = FileIconSource.fileType(ofName: Self.name)
        await store.load(key)
        for (widthName, width) in Self.widths {
            for (appearanceName, appearance) in RenderMatrix(suite: Self.self).appearances() {
                let block = FileDetailView(detail: Self.detail, icons: store)
                let window = SnapshotRenderer.window(
                    with: block, appearance: appearance, size: NSSize(width: width, height: Self.height)
                )
                try await SnapshotRenderer.render(
                    window, name: "f-getinfo-long-name-\(widthName)", appearance: appearanceName, in: directory
                )
                window.close()
            }
        }
    }
}
