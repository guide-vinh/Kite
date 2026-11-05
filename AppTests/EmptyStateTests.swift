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

    /// ⇧⇧ Search everywhere, Open file and Open folder (piece E2), the key caps read from each keymap preset (step
    /// 25): ⇧⇧ is the preset's fixed Search Everywhere key, as Settings → Keymap lists it; ⌘P in Kite classic, ⇧⌘O in
    /// JetBrains.
    @MainActor
    @Test(arguments: KeymapPreset.allCases)
    func editorHintsComeFromTheKeymap(preset: KeymapPreset) throws {
        let keymap = ShortcutRegistry.keymap(for: preset)
        let hints = EditorEmptyStateView.hints
        #expect(hints.map(\.key) == [.fixed(.searchEverywhere), .action(.quickOpen), .action(.openFolder)])
        let listed = try #require(KeymapTable.rows(for: keymap).first { $0.kind == .fixed(.searchEverywhere) })
        #expect(hints[0].keyCapText(in: keymap) == listed.shortcutText)
        #expect(hints[0].keyCapText(in: keymap) == "⇧⇧")
        for hint in hints.dropFirst() {
            guard case let .action(action) = hint.key else {
                Issue.record("\(hint.key) is not an action")
                continue
            }
            #expect(hint.keyCapText(in: keymap) == keymap.shortcut(for: action)?.displayText())
        }
        let expected = preset == .kiteClassic ? "⌘P" : "⇧⌘O"
        #expect(hints[1].keyCapText(in: keymap) == expected)
    }

    /// The ⇧⇧ cap follows the language's Shift glyph table (the same as Settings → Keymap).
    @MainActor
    @Test func searchEverywhereCapUsesTheLanguageGlyphs() throws {
        let keymap = ShortcutRegistry.keymap(for: .jetBrains)
        let vietnamese = try LocalizationBundle.bundle(for: "vi")
        let shift = ShortcutModifier.shift.glyph(bundle: vietnamese, locale: Locale(identifier: "vi"))
        let cap = EditorEmptyStateView.hints[0].keyCapText(
            in: keymap, bundle: vietnamese, locale: Locale(identifier: "vi")
        )
        #expect(cap == shift + shift)
    }

    @Test(arguments: [
        ("Editor", "editor.empty.title"), ("Editor", "editor.empty.message"),
        ("Editor", "editor.empty.hint.openFile"), ("Editor", "editor.empty.hint.openFolder"),
        ("Editor", "editor.empty.hint.searchEverywhere"),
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
