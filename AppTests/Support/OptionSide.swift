import AppKit
@testable import Kite
@testable import TerminalKit
import Testing

/// Which physical Option key a real key event says was held: the device-dependent bit a keyboard sets next to
/// `.option` (the bits the Kite terminal's Option-as-Meta reads, `TerminalInputConstants`).
enum OptionSide: CaseIterable, CustomStringConvertible {
    case left, right

    private var deviceMask: UInt64 {
        switch self {
        case .left: UInt64(TerminalInputConstants.leftOptionDeviceMask)
        case .right: UInt64(TerminalInputConstants.rightOptionDeviceMask)
        }
    }

    var description: String {
        switch self {
        case .left: "left ⌥"
        case .right: "right ⌥"
        }
    }

    /// `event` (a key-down with Option) with this side's device bit added; the characters stay the layout's.
    func applied(to event: NSEvent) throws -> NSEvent {
        let copy = try #require(event.cgEvent?.copy())
        copy.flags = CGEventFlags(rawValue: copy.flags.rawValue | deviceMask)
        return try #require(NSEvent(cgEvent: copy))
    }

    /// The real key-down of `shortcut`: one per Option side when it has Option, else the plain event.
    @MainActor
    static func keyDowns(for shortcut: Shortcut) throws -> [NSEvent] {
        let event = try RealKeyEvent.keyDown(for: shortcut)
        guard shortcut.modifiers.contains(.option) else {
            return [event]
        }
        return try allCases.map { try $0.applied(to: event) }
    }
}
