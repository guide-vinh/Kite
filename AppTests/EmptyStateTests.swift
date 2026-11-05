import Foundation
@testable import Kite
import Testing

/// The Floating Glass empty states (spec §2, handoff item 10): sizes, the editor's key cap hints read from
/// `ShortcutRegistry`, and their strings in English and Vietnamese.
struct EmptyStateTests {
    @Test func sizesFollowTheSpec() {
        #expect(EmptyStateStyle.pane.plateSize == 56)
        #expect(EmptyStateStyle.pane.plateRadius == 14)
        #expect(EmptyStateStyle.pane.glyphSize == 24)
        #expect(EmptyStateStyle.compact.plateSize == 48)
        #expect(EmptyStateStyle.compact.plateRadius == 12)
        #expect(EmptyStateStyle.compact.glyphSize == 22)
        #expect(EmptyStateStyle.pane.sidePadding == 24)
        #expect(EmptyStateStyle.compact.sidePadding == 16)
    }

    /// Fable's review of piece C: the sidebar's empty states sit at the top, 48 pt below the navigator; the editor and
    /// terminal states stay centred.
    @Test func sidebarStatesSitAtTheTop() {
        #expect(EmptyStatePlacement.sidebarTop.alignment == .top)
        #expect(EmptyStatePlacement.sidebarTop.topPadding == 48)
        #expect(EmptyStatePlacement.centred.alignment == .center)
        #expect(EmptyStatePlacement.centred.topPadding == 0)
    }

    /// ⌘P Open file and ⌘O Open folder, the key caps as the menus show them. (The mock's ⇧⇧ Search Everywhere has no
    /// `ShortcutRegistry` entry yet; it is not shown.)
    @MainActor
    @Test func editorHintsComeFromTheShortcutRegistry() {
        let hints = EditorEmptyStateView.hints
        #expect(hints.map(\.action) == [.quickOpen, .openFolder])
        for hint in hints {
            #expect(hint.keyCapText == ShortcutRegistry.shortcut(for: hint.action).displayText())
        }
        #expect(hints.first?.keyCapText == "⌘P")
    }

    @Test(arguments: [
        ("Editor", "editor.empty.title"), ("Editor", "editor.empty.message"),
        ("Editor", "editor.empty.hint.openFile"), ("Editor", "editor.empty.hint.openFolder"),
        ("Terminal", "terminal.empty.title"), ("Terminal", "terminal.empty.message"),
        ("Terminal", "terminal.empty.newTerminal"), ("Workspace", "git.notARepository.openInTerminal"),
    ])
    func stringsAreTranslated(table: String, key: String) throws {
        let english = try LocalizationBundle.bundle(for: "en").localizedString(forKey: key, value: nil, table: table)
        let vietnamese = try LocalizationBundle.bundle(for: "vi").localizedString(forKey: key, value: nil, table: table)
        #expect(english != key)
        #expect(vietnamese != key)
        #expect(english != vietnamese)
    }
}
