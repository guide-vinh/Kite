import CoreKit
import Foundation

/// The context menu of a file tree row, the tree's empty area or a Changes row: its items in display order (grouped
/// into sections separated by dividers), which are enabled, and the URLs each action works on. Pure.
///
/// - Folder: everything enabled; New File/Folder create inside it; Open Terminal Here opens in it.
/// - File, package or symlink (design choice: all behave as files, also a link the tree opens as a folder): everything
///   enabled; New File/Folder create in its parent; the terminal opens in the parent. Rename and Move to Trash act on
///   a symlink itself.
/// - Empty area (the project root): New File, New Folder, Open Terminal Here, Reveal in Finder and Copy Path are
///   enabled; Open with Default App, Copy Relative Path, Rename and Move to Trash are shown DISABLED (design choice:
///   the menu keeps one shape, so the root's limits are visible).
/// - Changes row (read-only panel, FR-GIT-12): Reveal, Open with Default App, Open Terminal Here (parent), Copy Path
///   and Copy Relative Path only. Reveal/Open/Terminal are disabled for a deleted file; Copy Relative Path is
///   disabled for a file outside the project root (repository root above the project folder).
/// Open Terminal Here is also disabled while no terminal tab can be opened (`canOpenTerminal`).
/// Quick Look (tree only, TREEQL, after Open with Default App): enabled on every row, a folder too (as Finder, ADR
/// 2026-12-15 tree-quick-look); shown disabled on the empty area (the project root, like Open with Default App).
/// Several selected rows (TREEMULTI-A): Open with Default App, Copy, Copy Path, Copy Relative Path (one line per item;
/// disabled when one lies outside the project) and Move to Trash act on all; the rest is shown DISABLED (they make
/// sense for one item only).
/// Copy, Paste and Duplicate (tree only, TREEMENU) are enabled exactly when ⌘C, ⌘V and ⌘D work (FR-TREE-27): Copy and
/// Duplicate on a row, never the project root; Paste only while the clipboard holds files (`canPaste`).
struct FileContextMenu: Equatable, Sendable {
    let target: FileContextTarget
    /// The item the actions act on: the row's URL, or the project root for the empty area (several rows: the first).
    let itemURL: URL
    /// Every item the actions act on: `[itemURL]`, or the selected rows in tree order.
    let itemURLs: [URL]
    /// Where New File… / New Folder… create; `nil` on Changes rows (no creation there).
    let creationFolder: URL?
    /// The working directory of Open Terminal Here.
    let terminalDirectory: URL
    /// "Copy Relative Path" text: relative to the project root, `/`-separated, one line per item; `nil` for the root
    /// or when an item lies outside it.
    let relativePath: String?
    /// Items in display order; a divider separates two sections.
    let sections: [[FileContextMenuItem]]

    init(target: FileContextTarget, projectRoot: URL, canOpenTerminal: Bool, canPaste: Bool) {
        self.target = target
        switch target {
        case let .treeItem(node):
            itemURL = node.url
            let folder = node.isActionFolder ? node.url : node.url.deletingLastPathComponent()
            creationFolder = folder
            terminalDirectory = folder
        case let .treeItems(nodes):
            itemURL = nodes.first?.url ?? projectRoot
            creationFolder = nil
            terminalDirectory = itemURL.deletingLastPathComponent()
        case .treeBackground:
            itemURL = projectRoot
            creationFolder = projectRoot
            terminalDirectory = projectRoot
        case let .change(url, _):
            itemURL = url
            creationFolder = nil
            terminalDirectory = url.deletingLastPathComponent()
        }
        itemURLs = if case let .treeItems(nodes) = target {
            nodes.map(\.url)
        } else {
            [itemURL]
        }
        let relativePaths = itemURLs.compactMap { ProjectRelativePath.text(of: $0, root: projectRoot) }
        relativePath = relativePaths.count == itemURLs.count ? relativePaths.joined(separator: "\n") : nil
        sections = Self.sections(
            for: target,
            hasRelativePath: relativePath != nil,
            canOpenTerminal: canOpenTerminal,
            canPaste: canPaste
        )
    }

    var items: [FileContextMenuItem] {
        sections.flatMap(\.self)
    }

    /// The enabled items in display order: a tree row's accessibility actions (VoiceOver's Actions).
    var enabledItems: [FileContextMenuItem] {
        items.filter(\.isEnabled)
    }

    /// Whether `action` is in the menu and enabled.
    func isEnabled(_ action: FileContextAction) -> Bool {
        items.first { $0.action == action }?.isEnabled ?? false
    }

    private static func sections(
        for target: FileContextTarget,
        hasRelativePath: Bool,
        canOpenTerminal: Bool,
        canPaste: Bool
    ) -> [[FileContextMenuItem]] {
        let isBackground = target == .treeBackground
        let exists = if case let .change(_, exists) = target {
            exists
        } else {
            true
        }
        let open: [FileContextMenuItem] = [
            FileContextMenuItem(action: .revealInFinder, isEnabled: exists),
            FileContextMenuItem(action: .openWithDefaultApp, isEnabled: exists && !isBackground),
            FileContextMenuItem(action: .openTerminalHere, isEnabled: exists && canOpenTerminal),
        ]
        let copy: [FileContextMenuItem] = [
            FileContextMenuItem(action: .copyPath, isEnabled: true),
            FileContextMenuItem(action: .copyRelativePath, isEnabled: hasRelativePath),
        ]
        if case .change = target {
            return [open, copy]
        }
        if case .treeItems = target {
            return severalItemSections(hasRelativePath: hasRelativePath)
        }
        return fullTreeSections(open: open, copy: copy, isBackground: isBackground, canPaste: canPaste)
    }

    /// The tree menu for one row or the empty area: creation, open, clipboard, copy paths, rename and trash.
    private static func fullTreeSections(
        open: [FileContextMenuItem],
        copy: [FileContextMenuItem],
        isBackground: Bool,
        canPaste: Bool
    ) -> [[FileContextMenuItem]] {
        let treeOpen = open.flatMap { item in
            item.action == .openWithDefaultApp
                ? [item, FileContextMenuItem(action: .quickLook, isEnabled: !isBackground)] : [item]
        }
        return [
            [FileContextMenuItem(action: .newFile, isEnabled: true),
             FileContextMenuItem(action: .newFolder, isEnabled: true)],
            treeOpen,
            [FileContextMenuItem(action: .copy, isEnabled: !isBackground),
             FileContextMenuItem(action: .paste, isEnabled: canPaste),
             FileContextMenuItem(action: .duplicate, isEnabled: !isBackground)],
            copy,
            [FileContextMenuItem(action: .rename, isEnabled: !isBackground)],
            [FileContextMenuItem(action: .moveToTrash, isEnabled: !isBackground)],
        ]
    }

    /// The tree menu's shape for several rows: only what acts on every item is enabled.
    private static func severalItemSections(hasRelativePath: Bool) -> [[FileContextMenuItem]] {
        let several: Set<FileContextAction> = [.openWithDefaultApp, .copy, .copyPath, .moveToTrash]
        let shape = sections(
            for: .treeBackground, hasRelativePath: true, canOpenTerminal: true, canPaste: true
        )
        return shape.map { section in
            section.map { item in
                let isEnabled = item.action == .copyRelativePath ? hasRelativePath : several.contains(item.action)
                return FileContextMenuItem(action: item.action, isEnabled: isEnabled)
            }
        }
    }
}
