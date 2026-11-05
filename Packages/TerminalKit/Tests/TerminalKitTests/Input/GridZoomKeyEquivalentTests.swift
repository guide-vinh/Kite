import AppKit
@testable import TerminalKit
import Testing

/// Port of `TerminalZoomKeyEquivalentTests` to the own view: View > Bigger (⌘+, and ⌘= without Shift), Smaller (⌘−)
/// and Actual Size (⌘0) are declined in `performKeyEquivalent` so they reach the main menu, and send nothing.
@MainActor
struct GridZoomKeyEquivalentTests {
    private struct Key {
        let characters: String
        let modifiers: NSEvent.ModifierFlags
        let keyCode: UInt16
    }

    /// ANSI key codes: `=`/`+` 24, `-` 27, `0` 29.
    private static let keys = [
        Key(characters: "+", modifiers: [.command, .shift], keyCode: 24),
        Key(characters: "=", modifiers: .command, keyCode: 24),
        Key(characters: "-", modifiers: .command, keyCode: 27),
        Key(characters: "0", modifiers: .command, keyCode: 29),
    ]

    @Test(arguments: [TerminalKeyboardMode.legacy, .kittyThirtyOne])
    func gridViewDeclinesZoomKeyEquivalents(mode: TerminalKeyboardMode) throws {
        let harness = try GridInputHarness.make(mode)
        for key in Self.keys {
            let event = try harness.appKitEvent(key.characters, keyCode: key.keyCode, modifiers: key.modifiers)
            #expect(harness.view.performKeyEquivalent(with: event) == false, "\(key.characters)")
            #expect(harness.window.contentView?.performKeyEquivalent(with: event) == false, "\(key.characters)")
            harness.view.keyDown(with: event)
        }
        #expect(harness.bytes.isEmpty)
    }
}
