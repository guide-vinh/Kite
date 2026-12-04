import ApplicationServices
import CoreGraphics
import Foundation
import LiveCheckCore

/// IDLEWIN: input that must be real (classic or focus-safe mode, the copy frontmost): ⌘ menu keys, ⇧⇧'s two shift
/// taps, a row's context menu. In background mode each is refused "needs idle" before anything is sent, so a check
/// built on them walks its setup and stops at its first such step as NOT RUN.
extension InputGate {
    /// Gap between the two shift taps of ⇧⇧ (well inside the app's double-tap window).
    static let doubleTapGap: Duration = .milliseconds(120)
    /// `kVK_Shift`.
    static let shiftKeyCode: CGKeyCode = 0x38

    /// A key posted as a real key event (never through the command channel).
    func sendReal(_ stroke: KeyStroke, what: String) async throws {
        try checkBackground(.realKey(what), name: what)
        try await send(stroke)
    }

    /// Two taps of the shift key (Search Everywhere).
    func doubleShift() async throws {
        try checkBackground(.realKey("⇧⇧"), name: "⇧⇧")
        try postModifierTap(keyCode: Self.shiftKeyCode, flags: .maskShift)
        try await Waiter.pause(Self.doubleTapGap)
        try postModifierTap(keyCode: Self.shiftKeyCode, flags: .maskShift)
    }

    /// Refuses in background mode a step whose result depends on the copy being the active app.
    func requireActiveCopy(_ what: String) throws {
        try checkBackground(.activeCopy(what), name: what)
    }

    /// AXShowMenu on an element of the copy: its context menu opens where the element is.
    func showContextMenu(_ element: AXElement) throws {
        try checkBackground(.contextMenu, name: "context menu")
        try showMenu(element)
    }
}
