import Foundation

/// Focus-safe mode (brief LC4): whether a check only reads the copy through Accessibility (and the window server,
/// defaults, files) or also sends it input (key or mouse events, AX actions, AX value changes).
/// - `readOnly` checks start in the background, whatever app is frontmost.
/// - `needsInput` checks start only while the copy is frontmost; else they are QUEUED, "waiting for focus".
/// The list is a declaration, checked at run time: `InputGate` refuses every input event while the copy is not
/// frontmost, so a check declared read-only that does ask for input is queued too (and the log says so).
public enum CheckInputNeed: String, Sendable, Equatable {
    case readOnly = "read-only"
    case needsInput = "needs input"

    /// Checks that send no input at all: V1.updater reads Info.plist, the copy's defaults, the menu bar by AX
    /// (the item is read, never pressed) and the copy's sockets. Every other implemented check presses, types or
    /// clicks at some step (the AX actions of `InputGate`).
    public static let readOnlyIDs: Set<String> = ["V1.updater"]

    public static func of(_ id: String) -> CheckInputNeed {
        readOnlyIDs.contains(id) ? .readOnly : .needsInput
    }
}
