import CoreKit
import Foundation
@testable import Kite
import Testing

/// The pure context menu model: items, enablement, creation folder, terminal folder and relative path per target.
struct FileContextMenuTests {
    private let root = URL(filePath: "/projects/kite", directoryHint: .isDirectory)
    private var src: URL {
        root.appending(path: "src", directoryHint: .isDirectory)
    }

    private let treeOrder: [FileContextAction] = [
        .newFile, .newFolder, .revealInFinder, .openWithDefaultApp, .quickLook, .openTerminalHere, .copy, .paste,
        .duplicate, .copyPath, .copyRelativePath, .rename, .moveToTrash,
    ]
    private let changeOrder: [FileContextAction] = [
        .revealInFinder, .openWithDefaultApp, .openTerminalHere, .copyPath, .copyRelativePath,
    ]

    private func menu(
        _ target: FileContextTarget,
        canOpenTerminal: Bool = true,
        canPaste: Bool = true
    ) -> FileContextMenu {
        FileContextMenu(target: target, projectRoot: root, canOpenTerminal: canOpenTerminal, canPaste: canPaste)
    }

    private func node(
        _ name: String,
        in parent: URL,
        isDirectory: Bool = false,
        isSymlink: Bool = false,
        isPackage: Bool = false
    ) -> FileNode {
        FileNode(
            url: parent.appending(path: name, directoryHint: isDirectory ? .isDirectory : .notDirectory),
            name: name, isDirectory: isDirectory, isHidden: false, isSymlink: isSymlink, isPackage: isPackage
        )
    }

    @Test func folderEnablesEverythingAndTargetsItself() {
        let folder = node("lib", in: src, isDirectory: true)
        let menu = menu(.treeItem(folder))
        #expect(menu.items.map(\.action) == treeOrder)
        let allEnabled = menu.items.allSatisfy(\.isEnabled)
        #expect(allEnabled)
        #expect(menu.creationFolder == folder.url)
        #expect(menu.terminalDirectory == folder.url)
        #expect(menu.itemURL == folder.url)
        #expect(menu.relativePath == "src/lib")
        #expect(menu.sections.count == 6)
    }

    @Test(arguments: [
        (false, false, "main.swift"), // plain file
        (true, false, "Kite.app"), // package
        (false, true, "link"), // symlink to a file
        (true, true, "linked-dir"), // symlink to a folder: not followed, behaves as a file
    ])
    func fileLikeItemsEnableEverythingAndTargetTheParent(isDirectory: Bool, isSymlink: Bool, name: String) {
        let item = node(
            name,
            in: src,
            isDirectory: isDirectory,
            isSymlink: isSymlink,
            isPackage: name.hasSuffix(".app")
        )
        let menu = menu(.treeItem(item))
        #expect(menu.items.map(\.action) == treeOrder)
        let allEnabled = menu.items.allSatisfy(\.isEnabled)
        #expect(allEnabled)
        #expect(menu.creationFolder?.standardizedFileURL == src.standardizedFileURL)
        #expect(menu.terminalDirectory.standardizedFileURL == src.standardizedFileURL)
        #expect(menu.itemURL == item.url)
        #expect(menu.relativePath == "src/\(name)")
    }

    @Test func backgroundIsTheProjectRootWithItsLimitsShownDisabled() {
        let menu = menu(.treeBackground)
        #expect(menu.items.map(\.action) == treeOrder)
        let enabled = Set(menu.items.filter(\.isEnabled).map(\.action))
        #expect(enabled == [.newFile, .newFolder, .openTerminalHere, .revealInFinder, .paste, .copyPath])
        #expect(menu.creationFolder == root)
        #expect(menu.terminalDirectory == root)
        #expect(menu.itemURL == root)
        #expect(menu.relativePath == nil)
    }

    /// TREEQL: Quick Look follows Open with Default App on a tree row, a folder included (Finder); on the empty area
    /// (the project root) it is shown disabled; a Changes row has none.
    @Test func quickLookIsOnEveryTreeRowAndDisabledOnTheProjectRoot() {
        let file = node("a.txt", in: src)
        let folder = node("lib", in: src, isDirectory: true)
        for target in [FileContextTarget.treeItem(file), .treeItem(folder)] {
            let menu = menu(target)
            #expect(menu.isEnabled(.quickLook))
            let open = menu.sections[1].map(\.action)
            #expect(open == [.revealInFinder, .openWithDefaultApp, .quickLook, .openTerminalHere])
        }
        let background = menu(.treeBackground)
        #expect(background.items.contains { $0.action == .quickLook })
        #expect(!background.isEnabled(.quickLook))
        let change = menu(.change(url: file.url, exists: true))
        #expect(!change.items.contains { $0.action == .quickLook })
    }

    /// A tree row's accessibility actions: the enabled items, in menu order.
    @Test func enabledItemsKeepMenuOrderAndDropDisabledOnes() {
        let file = node("a.txt", in: src)
        #expect(menu(.treeItem(file)).enabledItems.map(\.action) == treeOrder)
        #expect(menu(.treeItem(file), canOpenTerminal: false).enabledItems.map(\.action)
            == treeOrder.filter { $0 != .openTerminalHere })
        #expect(menu(.treeBackground).enabledItems.map(\.action)
            == [.newFile, .newFolder, .revealInFinder, .openTerminalHere, .paste, .copyPath])
    }

    /// Copy, Paste and Duplicate are enabled exactly when their keys work: Copy and Duplicate on a row (never the
    /// project root), Paste only while the clipboard holds files (FR-TREE-27).
    @Test(arguments: [true, false])
    func pasteIsEnabledOnlyWithFilesOnTheClipboard(canPaste: Bool) {
        let file = node("a.txt", in: src)
        let folder = node("lib", in: src, isDirectory: true)
        for target in [FileContextTarget.treeItem(file), .treeItem(folder), .treeBackground] {
            #expect(menu(target, canPaste: canPaste).isEnabled(.paste) == canPaste)
        }
        #expect(menu(.treeItem(file), canPaste: canPaste).isEnabled(.copy))
        #expect(menu(.treeItem(file), canPaste: canPaste).isEnabled(.duplicate))
        #expect(!menu(.treeBackground, canPaste: canPaste).isEnabled(.copy))
        #expect(!menu(.treeBackground, canPaste: canPaste).isEnabled(.duplicate))
        let change = menu(.change(url: file.url, exists: true), canPaste: canPaste)
        #expect(!change.items.contains { [.copy, .paste, .duplicate].contains($0.action) })
    }

    /// The items show the keys that do the same in the tree, in both presets: ⌘C, ⌘V, ⌘D and ⌘⌫.
    @Test(arguments: [KeymapPreset.kiteClassic, .jetBrains])
    func clipboardItemsShowTheTreeKeys(preset: KeymapPreset) {
        let keymap = ShortcutRegistry.keymap(for: preset)
        #expect(FileContextAction.copy.shortcut(in: keymap) == Shortcut(key: "c", modifiers: [.command]))
        #expect(FileContextAction.paste.shortcut(in: keymap) == Shortcut(key: "v", modifiers: [.command]))
        #expect(FileContextAction.duplicate.shortcut(in: keymap) == ShortcutRegistry.duplicateTreeItem)
        #expect(FileContextAction.moveToTrash.shortcut(in: keymap) == keymap.shortcut(for: .moveToTrash))
        #expect(FileContextAction.copyPath.shortcut(in: keymap) == nil)
    }

    @Test func existingChangeIsReadOnlyWithEverythingEnabled() {
        let url = src.appending(path: "main.swift")
        let menu = menu(.change(url: url, exists: true))
        #expect(menu.items.map(\.action) == changeOrder)
        let allEnabled = menu.items.allSatisfy(\.isEnabled)
        #expect(allEnabled)
        #expect(menu.creationFolder == nil)
        #expect(menu.terminalDirectory.standardizedFileURL == src.standardizedFileURL)
        #expect(menu.relativePath == "src/main.swift")
        #expect(!menu.isEnabled(.rename))
        #expect(!menu.isEnabled(.moveToTrash))
        #expect(!menu.isEnabled(.newFile))
    }

    @Test func deletedChangeDisablesRevealOpenAndTerminal() {
        let menu = menu(.change(url: src.appending(path: "gone.swift"), exists: false))
        #expect(menu.items.map(\.action) == changeOrder)
        let enabled = Set(menu.items.filter(\.isEnabled).map(\.action))
        #expect(enabled == [.copyPath, .copyRelativePath])
    }

    /// The repository root is above the project folder: a change outside the project has no relative path.
    @Test func changeOutsideTheProjectDisablesCopyRelativePath() {
        let outside = URL(filePath: "/projects/README.md")
        let menu = menu(.change(url: outside, exists: true))
        #expect(menu.relativePath == nil)
        #expect(!menu.isEnabled(.copyRelativePath))
        #expect(menu.isEnabled(.copyPath))
        #expect(menu.isEnabled(.revealInFinder))
        #expect(menu.terminalDirectory.standardizedFileURL == URL(filePath: "/projects/").standardizedFileURL)
    }

    @Test(arguments: [
        FileContextTarget.treeBackground,
        .change(url: URL(filePath: "/projects/kite/a.txt"), exists: true),
    ])
    func terminalIsDisabledWhenNoTabCanOpen(target: FileContextTarget) {
        #expect(!menu(target, canOpenTerminal: false).isEnabled(.openTerminalHere))
        #expect(menu(target, canOpenTerminal: true).isEnabled(.openTerminalHere))
    }

    @Test func relativePathIsSlashSeparatedWithoutDotPrefix() {
        let deep = root.appending(path: "a b/ü/c.txt")
        #expect(ProjectRelativePath.text(of: deep, root: root) == "a b/ü/c.txt")
        #expect(ProjectRelativePath.text(of: root, root: root) == nil)
        // `/projects/kite-other` shares the string prefix but is not inside `/projects/kite`.
        #expect(ProjectRelativePath.text(of: URL(filePath: "/projects/kite-other/x"), root: root) == nil)
        let rootWithoutSlash = URL(filePath: "/projects/kite", directoryHint: .notDirectory)
        #expect(ProjectRelativePath.text(of: deep, root: rootWithoutSlash) == "a b/ü/c.txt")
        #expect(ProjectRelativePath.absoluteText(of: root.appending(path: "src/", directoryHint: .isDirectory))
            == "/projects/kite/src")
        #expect(ProjectRelativePath.absoluteText(of: URL(filePath: "/", directoryHint: .isDirectory)) == "/")
    }

    // MARK: Several rows (TREEMULTI-A)

    @Test func severalRowsEnableOnlyWhatActsOnEveryItem() {
        let items = [node("a.txt", in: root), node("src", in: root, isDirectory: true), node("b.txt", in: src)]
        let several = menu(.treeItems(items), canOpenTerminal: true, canPaste: true)
        #expect(several.items.map(\.action) == treeOrder, "the same shape as one row")
        #expect(several.enabledItems.map(\.action) == [
            .openWithDefaultApp, .copy, .copyPath, .copyRelativePath, .moveToTrash,
        ])
        #expect(several.itemURLs == items.map(\.url))
        #expect(several.relativePath == "a.txt\nsrc\nsrc/b.txt")
        #expect(several.creationFolder == nil)
    }

    @Test func severalRowsWithOneOutsideTheProjectHaveNoRelativePath() {
        let outside = node("x.txt", in: URL(filePath: "/elsewhere", directoryHint: .isDirectory))
        let several = menu(.treeItems([node("a.txt", in: root), outside]))
        #expect(several.relativePath == nil)
        #expect(!several.isEnabled(.copyRelativePath))
        #expect(several.isEnabled(.copyPath))
    }
}
