import AppKit
import Carbon.HIToolbox
import Testing

/// Real `flagsChanged` events of the left Shift key (and ⌘), built as AppKit builds them from the hardware: a
/// `CGEvent` for the physical modifier key (never posted; no input reaches any app) converted by `NSEvent(cgEvent:)`.
@MainActor
enum ModifierKeyEvent {
    /// Shift going down (`flags` then hold Shift) or up (`flags` without it).
    static func shift(down: Bool, extra: CGEventFlags = []) throws -> NSEvent {
        try event(keyCode: kVK_Shift, flags: (down ? CGEventFlags.maskShift : []).union(extra))
    }

    /// ⌘ going down or up while `flags` are held.
    static func command(flags: CGEventFlags) throws -> NSEvent {
        try event(keyCode: kVK_Command, flags: flags)
    }

    private static func event(keyCode: Int, flags: CGEventFlags) throws -> NSEvent {
        let cgEvent = try #require(CGEvent(keyboardEventSource: nil, virtualKey: CGKeyCode(keyCode), keyDown: true))
        cgEvent.type = .flagsChanged
        cgEvent.flags = flags
        let event = try #require(NSEvent(cgEvent: cgEvent))
        #expect(event.type == .flagsChanged)
        return event
    }
}
