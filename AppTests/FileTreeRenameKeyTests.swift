import AppKit
import CoreKit
@testable import Kite
import SwiftUI
import Testing

/// The Rename key on the focused Files tree (TREEQL Q00, an old defect: Return on a selected row opened no rename
/// sheet on a real keyboard, before and after TREEQL). `FileTreeRenameKey` decides; `FileTreeRenameKeyCatcher` takes
/// the key in the real project window before the window sends it on.
@MainActor
struct FileTreeRenameKeyTests {
    private static let readme = SnapshotProject.root.appending(path: "README.md", directoryHint: .notDirectory)
    private static let returnKey = String(KeyEquivalent.return.character)
    private static let f6 = String(ShortcutRegistry.functionKey6)
    private let classic = ShortcutRegistry.keymap(for: .kiteClassic)
    private let jetBrains = ShortcutRegistry.keymap(for: .jetBrains)
    private let ready = FileTreeRenameKey.Context(isTreeFocused: true, isTreeWindow: true, hasSheet: false)

    @Test func returnIsRenameInKiteClassicOnly() {
        #expect(FileTreeRenameKey.isRenameKey(characters: Self.returnKey, modifierFlags: [], keymap: classic))
        #expect(FileTreeRenameKey.isRenameKey(characters: Self.returnKey, modifierFlags: [.capsLock], keymap: classic))
        #expect(!FileTreeRenameKey.isRenameKey(characters: Self.returnKey, modifierFlags: [.command], keymap: classic))
        #expect(!FileTreeRenameKey.isRenameKey(characters: Self.returnKey, modifierFlags: [], keymap: jetBrains))
        #expect(!FileTreeRenameKey.isRenameKey(characters: " ", modifierFlags: [], keymap: classic))
        #expect(!FileTreeRenameKey.isRenameKey(characters: nil, modifierFlags: [], keymap: classic))
    }

    @Test func shiftF6IsRenameInJetBrains() {
        let flags: NSEvent.ModifierFlags = [.shift, .function, .numericPad]
        #expect(FileTreeRenameKey.isRenameKey(characters: Self.f6, modifierFlags: flags, keymap: jetBrains))
        #expect(!FileTreeRenameKey.isRenameKey(characters: Self.f6, modifierFlags: [.function], keymap: jetBrains))
    }

    @Test func onlyTheFocusedTreeWithNoSheetTakesTheKey() {
        func catches(_ context: FileTreeRenameKey.Context) -> Bool {
            FileTreeRenameKey.catches(characters: Self.returnKey, modifierFlags: [], keymap: classic, context: context)
        }
        #expect(catches(ready))
        #expect(!catches(.init(isTreeFocused: false, isTreeWindow: true, hasSheet: false)), "the editor's Return")
        #expect(!catches(.init(isTreeFocused: true, isTreeWindow: false, hasSheet: false)), "another window's")
        #expect(!catches(.init(isTreeFocused: true, isTreeWindow: true, hasSheet: true)), "the name sheet's Return")
    }

    /// Return in the real project window, tree focused on README.md: the catcher starts the rename and drops the key;
    /// with the name sheet up, a second Return is not taken again.
    @Test func returnInTheFocusedTreeOpensTheRenameSheet() async throws {
        let project = SnapshotProject(gitResult: .success(GitStatusFactory.status(root: SnapshotProject.root)))
        project.fixture.store.set(true, for: AppSettings.sidebarVisible)
        project.fixture.store.set(false, for: AppSettings.terminalVisible)
        let workspace = try #require(await project.open())
        let content = ProjectWindowContent(viewModel: workspace).environment(\.keymap, classic)
        let window = SnapshotRenderer.window(with: content, appearance: .aqua)
        #expect(await Poll.until { workspace.tree.rows.contains { $0.node.url == Self.readme } })
        await workspace.select(Self.readme).value
        workspace.toggleToolWindow(.files)
        #expect(await Poll.until { workspace.toolWindows.focusedToolWindow == .files }, "tree focused")
        let catcher = try #require(
            FirstClickProbe.views(of: FileTreeRenameKeyCatcher.CatcherView.self, under: window.contentView).first
        )
        #expect(await Poll.until { catcher.isActive }, "the catcher sees the tree's focus")

        func pressReturn() -> Bool {
            catcher.handle(characters: Self.returnKey, modifierFlags: [], eventWindow: window)
        }
        #expect(pressReturn(), "Return is taken as Rename")
        #expect(workspace.actions.namePrompt?.kind == .rename(item: Self.readme, isFolder: false))
        #expect(await Poll.until { window.attachedSheet != nil }, "the rename sheet is up")
        #expect(!pressReturn(), "the sheet's Return is the sheet's")

        workspace.actions.cancelPrompt()
        #expect(await Poll.until { window.attachedSheet == nil })
        await project.close()
        window.close()
    }
}
