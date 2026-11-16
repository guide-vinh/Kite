import AppKit
@testable import Kite
import SwiftUI
import Testing

/// The terminal header's Maximize Terminal button (brief 42 A item 6): its tooltip names the current preset's key in
/// English and Vietnamese ("Maximize Terminal (…)", "Restore Layout (…)" while maximized), its VoiceOver label and
/// selected trait, its glyphs, and the header's room for it (the pills never run under it).
@MainActor
struct TerminalMaximizeButtonTests {
    private let english = Locale(identifier: "en_US")
    private let vietnamese = Locale(identifier: "vi_VN")

    @Test(arguments: KeymapPreset.allCases)
    func tooltipsNameThePresetKeyInBothLanguages(preset: KeymapPreset) throws {
        let keymap = ShortcutRegistry.keymap(for: preset)
        let en = try LocalizationBundle.bundle(for: "en")
        let vi = try LocalizationBundle.bundle(for: "vi")
        let key = try #require(keymap.shortcut(for: .toggleMaximizeTerminal))
        let enKey = key.displayText(bundle: en, locale: english)
        let viKey = key.displayText(bundle: vi, locale: vietnamese)
        #expect(enKey == (preset == .jetBrains ? "⇧⌘'" : "⇧⌘↩"))
        #expect(TerminalMaximizeHelpText.text(isMaximized: false, keymap: keymap, bundle: en, locale: english)
            == "Maximize Terminal (\(enKey))")
        #expect(TerminalMaximizeHelpText.text(isMaximized: true, keymap: keymap, bundle: en, locale: english)
            == "Restore Layout (\(enKey))")
        #expect(TerminalMaximizeHelpText.text(isMaximized: false, keymap: keymap, bundle: vi, locale: vietnamese)
            == "Phóng to Terminal (\(viKey))")
        #expect(TerminalMaximizeHelpText.text(isMaximized: true, keymap: keymap, bundle: vi, locale: vietnamese)
            == "Khôi phục bố cục (\(viKey))")
    }

    @Test func anUnboundKeyReadsTheNamesOnly() throws {
        let en = try LocalizationBundle.bundle(for: "en")
        let keymap = Keymap(preset: .jetBrains, bindings: [])
        #expect(TerminalMaximizeHelpText.text(isMaximized: false, keymap: keymap, bundle: en, locale: english)
            == "Maximize Terminal")
        #expect(TerminalMaximizeHelpText.text(isMaximized: true, keymap: keymap, bundle: en, locale: english)
            == "Restore Layout")
    }

    @Test func voiceOverLabelAndSelectedTrait() throws {
        let en = try LocalizationBundle.bundle(for: "en")
        let vi = try LocalizationBundle.bundle(for: "vi")
        #expect(TerminalMaximizeHelpText.label(bundle: en, locale: english) == "Maximize Terminal")
        #expect(TerminalMaximizeHelpText.label(bundle: vi, locale: vietnamese) == "Phóng to Terminal")
        let normal = TerminalMaximizeControl(isMaximized: false, toggle: {})
        let maximized = TerminalMaximizeControl(isMaximized: true, toggle: {})
        #expect(normal.accessibilityTraits == [])
        #expect(maximized.accessibilityTraits == .isSelected)
        #expect(normal.symbolName == "arrow.up.left.and.arrow.down.right")
        #expect(maximized.symbolName == "arrow.down.right.and.arrow.up.left")
        for control in [normal, maximized] {
            #expect(NSImage(systemSymbolName: control.symbolName, accessibilityDescription: nil) != nil)
        }
    }

    /// The header keeps room for three icon buttons after the pills: tabs that would reach under the maximize button
    /// scroll instead. Step 50: with the inline pills the agent chevron follows the sparkle (A2); while the pills
    /// scroll it hides, and the buttons take only the three icon buttons' room (W5).
    @Test func theHeaderReservesRoomForTheMaximizeButton() {
        let compact = Layout.terminalHeaderCompactButtonsWidth.base
        #expect(compact == 3 * (Layout.iconButtonSize.base + Layout.terminalPillSpacing.base))
        let buttons = Layout.terminalHeaderButtonsWidth.base
        #expect(buttons == compact + Layout.terminalAgentChevronWidth.base)
        let available = buttons + 3 * Layout.terminalTabMinWidth.base
        #expect(!TerminalTabStripLayout(available: available, count: 3).tabsOverflow)
        #expect(TerminalTabStripLayout(available: available - 1, count: 3).tabsOverflow)
    }
}
