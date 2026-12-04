import AppKit

/// Window > Next / Previous Project (⌘` / ⇧⌘`, CMDBACKTICK): one step through the open projects in rail order,
/// wrapping around at either end.
enum ProjectCycleDirection: Equatable {
    case next
    case previous

    /// The physical key left of "1" on ANSI keyboards (`kVK_ANSI_Grave`), the key the system's "Move focus to next
    /// window" uses. Matched by key code, so the shortcut works whatever character the layout or input method puts on
    /// that key (Vietnamese, dead keys).
    static let graveKeyCode: UInt16 = 50

    /// The modifiers that count: Caps Lock, Fn and the numeric-pad flag do not change the meaning.
    private static let relevantModifiers: NSEvent.ModifierFlags = [.command, .shift, .option, .control]

    /// The direction of a key-down with `keyCode` and `modifiers`: ⌘ on the grave key is next, ⇧⌘ previous; anything
    /// else is `nil`.
    init?(keyCode: UInt16, modifiers: NSEvent.ModifierFlags) {
        guard keyCode == Self.graveKeyCode else {
            return nil
        }
        switch modifiers.intersection(Self.relevantModifiers) {
        case [.command]: self = .next
        case [.command, .shift]: self = .previous
        default: return nil
        }
    }

    /// The project one step from `current` in `urls` (rail order), wrapping around; `nil` with fewer than two projects
    /// or when `current` is not among them.
    func neighbor(of current: URL, in urls: [URL]) -> URL? {
        guard urls.count > 1, let index = urls.firstIndex(of: current) else {
            return nil
        }
        let step = self == .next ? 1 : urls.count - 1
        return urls[(index + step) % urls.count]
    }
}
