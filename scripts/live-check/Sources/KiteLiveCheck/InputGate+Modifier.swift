import CoreGraphics
import LiveCheckCore

extension InputGate {
    /// AUDIT3: a lone modifier key pressed and released (flagsChanged down with its flag, then up with none), e.g.
    /// Shift for the double-Shift Search Everywhere. Classic mode only (background has no route for it).
    func tapModifier(virtualKey: UInt16, flag: CGEventFlags) throws {
        try checkBackground(.pointer("modifier tap"), name: "modifier tap")
        for keyDown in [true, false] {
            guard let event = CGEvent(keyboardEventSource: nil, virtualKey: virtualKey, keyDown: keyDown)
            else { throw InputGateError.eventCreationFailed("modifier tap") }
            event.type = .flagsChanged
            event.flags = keyDown ? flag : []
            try post(event)
        }
    }

    /// IDLEWIN: one tap of a modifier key (flagsChanged down with `flags`, then up with none), posted to the copy.
    func postModifierTap(keyCode: CGKeyCode, flags: CGEventFlags) throws {
        for down in [true, false] {
            guard let event = CGEvent(keyboardEventSource: nil, virtualKey: keyCode, keyDown: down)
            else { throw InputGateError.eventCreationFailed("modifier tap") }
            event.type = .flagsChanged
            event.flags = down ? flags : []
            try post(event)
        }
    }
}
