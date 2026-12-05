import ApplicationServices
import CoreGraphics
import Foundation
import LiveCheckCore

/// IDLEWIN: a click with the real pointer (IW.edit's caret click, IW.ctx's right click). A PID-posted click
/// (`click(at:)`) leaves the HID cursor where it was, and AppKit's text selection tracking reads the cursor, not the
/// posted event's location, so on a Mac whose cursor is elsewhere the click lands there. The cursor is put on the
/// point and the press is posted at the HID tap as a hand makes it (`postDragPointer`), only where a window of the
/// copy is the frontmost one (`flags`: modifiers the press carries, ⌘ for a terminal link, CROSSMODE); every event passes the focus guard, and the cursor is put back where it was. Refused
/// "needs idle" in background mode.
extension InputGate {
    /// `kVK_Command`.
    static let commandKeyCode: CGKeyCode = 0x37

    enum PointerButton: Sendable {
        case left
        case right
    }

    func pointerClick(at point: CGPoint, button: PointerButton = .left, flags: CGEventFlags = []) async throws {
        let what = button == .left ? "real-pointer click" : "real-pointer right click"
        try checkBackground(button == .left ? .pointer(what) : .contextMenu, name: what)
        guard Self.windowOwner(at: point) == pid else {
            throw InputGateError.elementNotInCopy("\(what): no window of the copy is in front at \(point)")
        }
        let home = CGEvent(source: nil)?.location
        defer {
            if let home {
                warpCursor(home)
            }
        }
        let (down, up, mouse): (CGEventType, CGEventType, CGMouseButton) = switch button {
        case .left: (.leftMouseDown, .leftMouseUp, .left)
        case .right: (.rightMouseDown, .rightMouseUp, .right)
        }
        try checkFocus()
        try postDragPointer(.mouseMoved, at: point, from: point) // The cursor goes there, as a hand moves it.
        try await Waiter.pause(Timing.pointerDragHold)
        for type in [down, up] {
            try checkFocus()
            try postDragPointer(type, at: point, from: point, button: mouse, flags: flags)
            try await Waiter.pause(Timing.dragEventGap)
        }
        if !flags.isEmpty {
            // CROSSMODE: a HID-posted press carrying ⌘ leaves ⌘ down in the HID state (every later event then reads
            // as ⌘ + key, hosted run 47501573824); a flagsChanged with no flags releases it.
            guard let release = CGEvent(keyboardEventSource: nil, virtualKey: Self.commandKeyCode, keyDown: false)
            else { throw InputGateError.eventCreationFailed("modifier release") }
            release.type = .flagsChanged
            release.flags = []
            release.post(tap: .cghidEventTap)
        }
    }
}
