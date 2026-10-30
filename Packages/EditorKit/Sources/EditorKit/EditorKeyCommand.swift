import AppKit

/// A key combination the editor handles itself while it has keyboard focus (e.g. ⌃Tab to switch editor tabs, which
/// a menu item cannot also take). The App passes its shortcuts in; EditorKit defines none.
public struct EditorKeyCommand: Sendable {
    /// The key as typed without modifiers (`"\t"` for Tab; ⇧Tab's back-tab character also matches Tab).
    public let key: Character
    /// Exactly these modifiers (of ⌘ ⇧ ⌥ ⌃) must be down.
    public let modifiers: NSEvent.ModifierFlags
    public let action: @MainActor @Sendable () -> Void

    public init(
        key: Character,
        modifiers: NSEvent.ModifierFlags,
        action: @escaping @MainActor @Sendable () -> Void
    ) {
        self.key = key
        self.modifiers = modifiers
        self.action = action
    }

    /// The modifiers a key command compares; others (Caps Lock, Fn, numeric pad) are ignored.
    static let comparedModifiers: NSEvent.ModifierFlags = [.command, .shift, .option, .control]

    /// The back-tab character AppKit reports for ⇧Tab, and Tab.
    private static let backTab = String(utf16CodeUnits: [unichar(NSBackTabCharacter)], count: 1)
    private static let tab = String(utf16CodeUnits: [unichar(NSTabCharacter)], count: 1)

    /// Whether `event` is a key-down of this command.
    func matches(_ event: NSEvent) -> Bool {
        guard event.type == .keyDown, var characters = event.charactersIgnoringModifiers else {
            return false
        }
        if characters == Self.backTab {
            characters = Self.tab
        }
        let flags = event.modifierFlags.intersection(Self.comparedModifiers)
        return characters == String(key) && flags == modifiers.intersection(Self.comparedModifiers)
    }
}
