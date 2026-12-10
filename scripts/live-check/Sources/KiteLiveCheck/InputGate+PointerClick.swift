import ApplicationServices
import CoreGraphics
import Foundation
import LiveCheckCore

/// IDLEWIN: a click with the real pointer (IW.edit's caret click, IW.ctx's right click). A PID-posted click
/// (`click(at:)`) leaves the HID cursor where it was, and AppKit's text selection tracking reads the cursor, not the
/// posted event's location, so on a Mac whose cursor is elsewhere the click lands there. The cursor is put on the
/// point and the press is posted at the HID tap as a hand makes it (`postDragPointer`), only where a window of the
/// copy is the frontmost one; every event passes the focus guard, and the cursor is put back where it was. Refused
/// "needs idle" in background mode. `modifiers` ride on the press and release (TT.imagelink's ⌘-click on a link).
/// With `approach` the pointer first comes from a few points away (`PointerApproach`), as a hand moves onto a terminal
/// folder path: the terminal opens a path only when its hover check finished before the press (F1HARNESS).
extension InputGate {
    enum PointerButton: Sendable {
        case left
        case right
    }

    func pointerClick(
        at point: CGPoint, button: PointerButton = .left, modifiers: KeyModifiers = [],
        isStatusItem: Bool = false, approach: Bool = false
    ) async throws {
        let what = button == .left ? "real-pointer click" : "real-pointer right click"
        try checkBackground(button == .left ? .pointer(what) : .contextMenu, name: what)
        guard isStatusItem || Self.windowOwner(at: point) == pid else {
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
        var previous = point
        if approach {
            previous = try await pointerApproach(to: point)
        }
        try checkFocus()
        try postDragPointer(.mouseMoved, at: point, from: previous) // The cursor goes there, as a hand moves it.
        try await Waiter.pause(Timing.pointerDragHold)
        for type in [down, up] {
            try checkFocus()
            try postDragPointer(type, at: point, from: point, button: mouse, flags: EventFlags.flags(for: modifiers))
            try await Waiter.pause(Timing.dragEventGap)
        }
        try releaseModifiers(modifiers)
    }

    /// The approach's moves (`PointerApproach`), each through the focus guard with a pause after it; the last point.
    private func pointerApproach(to point: CGPoint) async throws -> CGPoint {
        var previous = CGEvent(source: nil)?.location ?? point
        for step in PointerApproach.points(to: point) {
            try checkFocus()
            try postDragPointer(.mouseMoved, at: step, from: previous)
            try await Waiter.pause(Timing.pointerApproachGap)
            previous = step
        }
        return previous
    }

    /// `kVK_Command`, `kVK_Shift`, `kVK_Option`, `kVK_Control`.
    private static let modifierKeyCodes: [(KeyModifiers, CGKeyCode)] = [
        (.command, 0x37), (.shift, 0x38), (.option, 0x3A), (.control, 0x3B),
    ]

    /// A click posted at the HID tap with modifier flags leaves the window server's modifier state held, so the keys
    /// typed next arrive with them (hosted run 47504216474: every later command typed into the terminal was lost).
    /// Each modifier's release (flagsChanged with no flags) is posted at the HID tap, as a hand lifting the key.
    func releaseModifiers(_ modifiers: KeyModifiers) throws {
        for (modifier, keyCode) in Self.modifierKeyCodes where modifiers.contains(modifier) {
            try postModifierRelease(keyCode: keyCode)
        }
    }
}
