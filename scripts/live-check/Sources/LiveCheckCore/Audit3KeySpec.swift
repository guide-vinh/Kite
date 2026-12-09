import Foundation

/// AUDIT3: parses a key written in an `A3.script` step file, e.g. `cmd+shift+o`, `down`, `esc`, `shift+tab`,
/// `ctrl+cmd+t`, `cmd+grave`. Modifiers first, joined by `+`; the last part is a `KeyCode` case name or an alias.
public enum Audit3KeySpec {
    static let aliases: [String: KeyCode] = [
        "esc": .escape, "return": .returnKey, "enter": .returnKey, "up": .upArrow, "down": .downArrow,
        "left": .leftArrow, "right": .rightArrow, "backtick": .grave, "`": .grave, "space": .space,
        "pgup": .pageUp, "pgdn": .pageDown, ",": .comma, ".": .period, "/": .slash, "=": .equal, "-": .minus,
        "0": .zero, "1": .one, "2": .two, "3": .three, "4": .four, "5": .five, "6": .six, "7": .seven,
        "8": .eight, "9": .nine, "backspace": .delete, "del": .forwardDelete, "]": .rightBracket, "[": .leftBracket,
    ]
    static let modifierNames: [String: KeyModifiers] = [
        "cmd": .command, "command": .command, "shift": .shift, "opt": .option, "option": .option, "alt": .option,
        "ctrl": .control, "control": .control, "fn": .function,
    ]

    /// The modifier with that name, or `nil`.
    public static func modifier(_ name: String) -> KeyModifiers? {
        modifierNames[name.lowercased()]
    }

    /// The stroke, or `nil` when a part is unknown.
    public static func parse(_ spec: String) -> KeyStroke? {
        let parts = spec.lowercased().split(separator: "+", omittingEmptySubsequences: false).map(String.init)
        guard let last = parts.last, !last.isEmpty else { return nil }
        var modifiers: KeyModifiers = []
        for part in parts.dropLast() {
            guard let modifier = modifierNames[part] else { return nil }
            modifiers.insert(modifier)
        }
        guard let key = aliases[last] ?? KeyCode.allCases.first(where: { "\($0)".lowercased() == last }) else {
            return nil
        }
        return KeyStroke(key, modifiers)
    }
}
