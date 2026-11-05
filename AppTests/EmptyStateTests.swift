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

    /// Open file and Open folder, the key caps as the menus show them in each keymap preset (step 25): ⌘P in Kite
    /// classic, ⇧⌘O in JetBrains. (The mock's ⇧⇧ Search Everywhere is not a menu shortcut; it is not shown.)
    @MainActor
    @Test(arguments: KeymapPreset.allCases)
    func editorHintsComeFromTheKeymap(preset: KeymapPreset) {
        let keymap = ShortcutRegistry.keymap(for: preset)
        let hints = EditorEmptyStateView.hints
        #expect(hints.map(\.action) == [.quickOpen, .openFolder])
        for hint in hints {
            #expect(hint.keyCapText(in: keymap) == keymap.shortcut(for: hint.action)?.displayText())
        }
        let expected = preset == .kiteClassic ? "⌘P" : "⇧⌘O"
        #expect(hints.first?.keyCapText(in: keymap) == expected)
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
