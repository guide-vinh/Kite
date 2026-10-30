import Foundation
@testable import Kite
import Testing

/// The editor tab menu model: items per tab position, Keep Open only for the preview, a single tab, a file outside
/// the project.
struct EditorTabContextMenuTests {
    private static let root = URL(filePath: "/project", directoryHint: .isDirectory)
    private static let file = URL(filePath: "/project/src/a.swift", directoryHint: .notDirectory)

    private func menu(
        url: URL = Self.file, isPreview: Bool = false, index: Int, count: Int
    ) -> EditorTabContextMenu {
        EditorTabContextMenu(
            tabID: UUID(), url: url, isPreview: isPreview, index: index, count: count, projectRoot: Self.root
        )
    }

    private func enabled(_ menu: EditorTabContextMenu) -> [EditorTabContextAction] {
        menu.items.filter(\.isEnabled).map(\.action)
    }

    @Test func permanentTabInTheMiddleHasEveryItemButKeepOpen() {
        let menu = menu(index: 1, count: 3)
        #expect(menu.sections.map { $0.map(\.action) } == [
            [.close, .closeOthers, .closeTabsToTheRight],
            [.revealInFileTree, .revealInFinder, .copyPath, .copyRelativePath],
        ])
        #expect(enabled(menu) == menu.items.map(\.action), "everything enabled")
        #expect(menu.relativePath == "src/a.swift")
    }

    @Test func previewTabAddsKeepOpen() {
        let menu = menu(isPreview: true, index: 0, count: 2)
        #expect(menu.sections[0].map(\.action) == [.close, .closeOthers, .closeTabsToTheRight, .keepOpen])
        #expect(menu.isEnabled(.keepOpen))
    }

    @Test func lastTabCannotCloseTabsToTheRight() {
        let menu = menu(index: 2, count: 3)
        #expect(!menu.isEnabled(.closeTabsToTheRight))
        #expect(menu.isEnabled(.closeOthers))
    }

    @Test func singleTabCanOnlyCloseItself() {
        let menu = menu(index: 0, count: 1)
        #expect(menu.isEnabled(.close))
        #expect(!menu.isEnabled(.closeOthers))
        #expect(!menu.isEnabled(.closeTabsToTheRight))
        #expect(!menu.isEnabled(.keepOpen), "not in the menu for a permanent tab")
    }

    /// A Changes row can open a file of a repository whose root is above the project folder.
    @Test func fileOutsideTheProjectCannotBeRevealedInTheTreeOrCopiedRelative() {
        let outside = URL(filePath: "/repo/README.md", directoryHint: .notDirectory)
        let menu = menu(url: outside, index: 0, count: 2)
        #expect(!menu.isEnabled(.revealInFileTree))
        #expect(!menu.isEnabled(.copyRelativePath))
        #expect(menu.isEnabled(.revealInFinder))
        #expect(menu.isEnabled(.copyPath))
        #expect(menu.relativePath == nil)
    }

    @Test func sharedItemsUseTheFileMenuTitles() {
        #expect(EditorTabContextAction.revealInFinder.tableName == "Workspace")
        #expect(EditorTabContextAction.copyPath.tableName == "Workspace")
        #expect(EditorTabContextAction.copyRelativePath.tableName == "Workspace")
        #expect(EditorTabContextAction.keepOpen.tableName == "Editor")
    }
}
