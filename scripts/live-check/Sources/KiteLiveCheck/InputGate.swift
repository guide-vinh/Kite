import ApplicationServices
import CoreGraphics
import Foundation
import LiveCheckCore

/// The ONLY way the harness sends input to anything. Before every single event it asks `FocusGuard` whether the
/// copy is frontmost and throws `.focusLost` / `.runAborted` otherwise (`.screenLocked`, no loss counted, while the
/// screen is locked). Key and mouse events are posted to the copy's PID (`postToPid`), never globally; Accessibility
/// actions only on elements of the copy's PID (and Finder's close buttons for `closeapp`, hosted). One exception
/// (HARNESS2): the copy's own open-panel service instance (`OpenPanelServiceLocator`), which serves the open panel's
/// file browser and Go to sheet, may get key events and Accessibility actions too. No other file may call
/// `CGEvent…post`, `AXUIElementPerformAction` or `AXUIElementSetAttributeValue` (enforced by `InputGateUsageTests`).
///
/// Background mode (LIVEFREE, `RunMode.background`): no frontmost check (the person uses the Mac); Accessibility
/// actions and values still only on the copy's elements, keys and typing through the copy's command channel
/// (`CopyHookClient`, never a window-server event), and every step `BackgroundInput` has no route for throws
/// `.needsIdle`. Each step is noted to `stealWatch`, which counts a copy that comes to the front right after one.
@MainActor
final class InputGate {
    private(set) var pid: pid_t
    let identity: CopyIdentity
    private let frontmost: FrontmostAppReader
    let console: Console
    private(set) var focusGuard: FocusGuard
    /// Focus-safe mode: a copy that is not frontmost refuses the event with `.needsFocus` (no loss counted).
    let mode: RunMode
    /// Focus-safe mode: events refused because the copy was not frontmost, over the run. `CheckRunner` turns a check
    /// with a refusal into QUEUED even when its own code caught the error, since its verdict lacks those steps.
    private(set) var focusRefusals = 0
    /// Background mode: told about every step, so a copy that comes to the front right after one is caught.
    var stealWatch: FocusStealWatch?
    lazy var hook = CopyHookClient(bundleID: identity.bundleID)

    /// HARNESSSTUCK: what the run does after a focus loss (`FocusRecoveryPolicy`; hosted runner only differs).
    let recovery: FocusRecoveryPolicy

    init(
        pid: pid_t, identity: CopyIdentity, console: Console, mode: RunMode = .classic,
        recovery: FocusRecoveryPolicy = FocusRecoveryPolicy(hosted: nil)
    ) {
        self.mode = mode
        self.pid = pid
        self.identity = identity
        self.console = console
        frontmost = FrontmostAppReader(identity: identity)
        self.recovery = recovery
        focusGuard = FocusGuard(identity: identity, maxLosses: recovery.maxFocusLosses)
    }

    /// The frontmost app's bundle id, combined strictly (see `FrontmostAppReader`).
    var frontmostBundleID: String? {
        frontmost.frontmostBundleID
    }

    /// After a relaunch (`CheckContext.relaunch`): the new PID of the same copy. The focus guard and its loss count
    /// stay, since they span the run.
    func retarget(pid newPID: pid_t) {
        console.line("input gate: pid \(pid) → \(newPID)")
        pid = newPID
    }

    /// Lets `FocusRegainer` count a loss on the run's one guard.
    func updateFocusGuard<Result>(_ body: (inout FocusGuard) -> Result) -> Result {
        body(&focusGuard)
    }

    // MARK: Accessibility actions

    func press(_ element: AXElement) throws {
        try perform(kAXPressAction, on: element)
    }

    func showMenu(_ element: AXElement) throws {
        try perform(kAXShowMenuAction, on: element)
    }

    func perform(_ action: String, on element: AXElement) throws {
        try requireCopy(element)
        try checkBackground(.accessibilityAction(action), name: action)
        try checkFocus()
        let result = AXUIElementPerformAction(element.raw, action as CFString)
        guard result == .success
        else { throw InputGateError.accessibilityFailed(action: action, code: result.rawValue) }
    }

    /// `closeapp` (FIXBASICS6), hosted only: a Finder window's close button, the one press outside the copy.
    func pressFinderClose(_ button: AXElement, finder: pid_t) throws -> AXError {
        guard Self.isHostedRunner, button.pid == finder else {
            throw InputGateError.needsIdle("closeapp: hosted only")
        }
        return AXUIElementPerformAction(button.raw, kAXPressAction as CFString)
    }

    /// Sets a text field's value (`AXValue`); the way settings text goes in (never the pasteboard).
    func setValue(_ text: String, on element: AXElement) throws {
        try setAttribute(kAXValueAttribute, to: text as CFString, on: element)
    }

    func setAttribute(_ name: String, to value: CFTypeRef, on element: AXElement) throws {
        try requireCopy(element)
        try checkBackground(.accessibilityValue(name), name: "set \(name)")
        try checkFocus()
        let result = AXUIElementSetAttributeValue(element.raw, name as CFString, value)
        guard result == .success else { throw InputGateError.accessibilityFailed(action: name, code: result.rawValue) }
    }

    /// LC8: asks the copy (application element of `pid`, which must be the copy: `CopyLauncher` passes the PID it
    /// launched and verified) for its full Accessibility tree, as an assistive app does (`EnhancedUIReading`). Not
    /// input: no event, no focus change, nothing the copy's views receive; so no focus check, which lets a launch in
    /// the background ask for it. Returns the set's `AXError`.
    static func requestEnhancedUserInterface(pid: pid_t) -> AXError {
        AXUIElementSetAttributeValue(
            AXUIElementCreateApplication(pid), EnhancedUIReading.attribute as CFString, kCFBooleanTrue
        )
    }

    // MARK: Key events (posted to the copy's PID)

    func send(_ stroke: KeyStroke) async throws {
        if mode == .background {
            return try await sendThroughHook(stroke)
        }
        for keyDown in [true, false] {
            guard let event = CGEvent(keyboardEventSource: nil, virtualKey: stroke.key.rawValue, keyDown: keyDown)
            else { throw InputGateError.eventCreationFailed("\(stroke)") }
            event.flags = EventFlags.flags(for: stroke.modifiers)
            try post(event)
        }
    }

    /// Types a Unicode string, one key event pair per UTF-16 unit, with `Timing.keyEventGap` between them.
    func type(_ text: String) async throws {
        if mode == .background {
            return try await typeThroughHook(text)
        }
        for unit in text.utf16 {
            for keyDown in [true, false] {
                guard let event = CGEvent(keyboardEventSource: nil, virtualKey: 0, keyDown: keyDown) else {
                    throw InputGateError.eventCreationFailed("text")
                }
                var character = unit
                event.flags = [] // Never the HID state's modifiers: a held ⌘ would turn the text into shortcuts.
                event.keyboardSetUnicodeString(stringLength: 1, unicodeString: &character)
                try post(event)
            }
            try await Waiter.pause(Timing.keyEventGap)
        }
    }

    /// HARNESS2: a key stroke posted to the copy's own open-panel service instance (checked again here, so no other
    /// process gets it), with the same focus check before each event.
    func sendToPanelService(_ stroke: KeyStroke, servicePID: pid_t) async throws {
        try checkBackground(.panelServiceKey, name: "\(stroke) to the open panel")
        guard OpenPanelServiceLocator.isCopysService(servicePID, copy: pid) else {
            throw InputGateError.elementNotInCopy("pid \(servicePID) is not the copy's open-panel service")
        }
        for keyDown in [true, false] {
            guard let event = CGEvent(keyboardEventSource: nil, virtualKey: stroke.key.rawValue, keyDown: keyDown)
            else { throw InputGateError.eventCreationFailed("\(stroke)") }
            event.flags = EventFlags.flags(for: stroke.modifiers)
            try checkFocus()
            event.postToPid(servicePID)
        }
    }

    // MARK: Mouse events (posted to the copy's PID; the real cursor is not moved)

    /// A click at a point in global screen coordinates (top-left origin). Use only when no Accessibility action does
    /// the job, and say so in the check's result.
    func click(at point: CGPoint, modifiers: KeyModifiers = [], clickCount: Int = 1) async throws {
        try checkBackground(.pointer("click"), name: "click")
        for type in [CGEventType.leftMouseDown, .leftMouseUp] {
            guard let event = CGEvent(
                mouseEventSource: nil, mouseType: type, mouseCursorPosition: point, mouseButton: .left
            ) else { throw InputGateError.eventCreationFailed("click") }
            event.flags = EventFlags.flags(for: modifiers)
            event.setIntegerValueField(.mouseEventClickState, value: Int64(clickCount))
            try post(event)
        }
    }

    /// A drag in global screen coordinates (top-left origin), events per `DragPath`: leftMouseDown, `steps`
    /// leftMouseDragged, leftMouseUp, each posted to the copy's PID with the focus guard before it (so a focus loss
    /// mid-drag stops it); the real cursor is not moved. Use only when no Accessibility action does the job, and say
    /// so in the check's result.
    func drag(from start: CGPoint, to end: CGPoint, steps: Int) async throws {
        try checkBackground(.pointer("drag"), name: "drag")
        for step in DragPath.events(from: start, to: end, steps: steps) {
            let type: CGEventType = switch step.phase {
            case .down: .leftMouseDown
            case .dragged: .leftMouseDragged
            case .up: .leftMouseUp
            }
            guard let event = CGEvent(
                mouseEventSource: nil, mouseType: type, mouseCursorPosition: step.point, mouseButton: .left
            ) else { throw InputGateError.eventCreationFailed("drag") }
            try post(event)
            try await Waiter.pause(Timing.dragEventGap)
        }
    }

    func scroll(lines: Int32, at point: CGPoint) throws {
        try checkBackground(.pointer("scroll"), name: "scroll")
        guard let event = CGEvent(
            scrollWheelEvent2Source: nil, units: .line, wheelCount: 1, wheel1: lines, wheel2: 0, wheel3: 0
        ) else { throw InputGateError.eventCreationFailed("scroll") }
        event.location = point
        try post(event)
    }

    // MARK: Guarding

    /// Internal for the extensions (`tapModifier`).
    func post(_ event: CGEvent) throws {
        try checkFocus()
        event.postToPid(pid)
    }

    /// BASICS2, hosted runner only. No focus guard.
    func postHosted(_ event: CGEvent) throws {
        try HostedHand(gate: self).requireHosted(); event.post(tap: .cghidEventTap)
    }

    func checkFocus() throws {
        guard SessionReader.current().isUsable else {
            console.line("input refused: \(SessionLockState.lockedReason)")
            throw InputGateError.screenLocked
        }
        if mode == .background {
            return
        }
        let front = frontmost.frontmostBundleID
        if mode == .focusSafe, front != identity.bundleID {
            let reason = FocusQueuePolicy.queuedReason(frontmostBundleID: front)
            console.line("input refused: \(reason)")
            focusRefusals += 1
            throw InputGateError.needsFocus(reason)
        }
        switch focusGuard.evaluate(frontmostBundleID: front) {
        case .proceed:
            return
        case let .failCheck(reason):
            console.line("input refused: \(reason)")
            throw InputGateError.focusLost(reason)
        case let .abortRun(reason):
            console.line("input refused, run stops: \(reason)")
            throw InputGateError.runAborted(reason)
        }
    }

    /// The real-pointer drag's events (`InputGate+PointerDrag`), kept here with every other input API call.
    func postPointer(_ type: CGEventType, at point: CGPoint) throws {
        guard let event = CGEvent(
            mouseEventSource: nil, mouseType: type, mouseCursorPosition: point, mouseButton: .left
        ) else { throw InputGateError.eventCreationFailed("pointer drag") }
        event.post(tap: .cghidEventTap)
    }

    /// One event of the drag (or of a real-pointer click with `button`) as a hand makes it: from the HID system state
    /// source, click state 1 (a real press; AppKit reads 0 as no click) and, for a drag or move event, the move since
    /// the last one as its delta (AppKit's drag threshold and SwiftUI's drag read the deltas). Posted at the HID tap,
    /// so the cursor follows.
    func postDragPointer(
        _ type: CGEventType, at point: CGPoint, from previous: CGPoint, button: CGMouseButton = .left,
        flags: CGEventFlags = [], clickCount: Int = 1
    ) throws {
        let source = CGEventSource(stateID: .hidSystemState)
        guard let event = CGEvent(
            mouseEventSource: source, mouseType: type, mouseCursorPosition: point, mouseButton: button
        ) else { throw InputGateError.eventCreationFailed("pointer drag") }
        event.setIntegerValueField(.mouseEventClickState, value: Int64(clickCount))
        if !flags.isEmpty {
            event.flags = flags
        }
        if type == .leftMouseDragged || type == .mouseMoved {
            event.setIntegerValueField(.mouseEventDeltaX, value: Int64((point.x - previous.x).rounded()))
            event.setIntegerValueField(.mouseEventDeltaY, value: Int64((point.y - previous.y).rounded()))
        }
        event.post(tap: .cghidEventTap)
    }

    /// IMGLINK: a modifier's release (flagsChanged, no flags) at the HID tap, after `pointerClick` carried it.
    func postModifierRelease(keyCode: CGKeyCode) throws {
        guard let event = CGEvent(keyboardEventSource: nil, virtualKey: keyCode, keyDown: false)
        else { throw InputGateError.eventCreationFailed("modifier release") }
        event.type = .flagsChanged
        event.flags = []
        event.post(tap: .cghidEventTap)
    }

    func warpCursor(_ point: CGPoint) {
        CGWarpMouseCursorPosition(point)
    }

    private func requireCopy(_ element: AXElement) throws {
        guard let owner = element.pid,
              owner == pid || OpenPanelServiceLocator.isCopysService(owner, copy: pid)
        else {
            throw InputGateError
                .elementNotInCopy("element pid \(element.pid.map(String.init) ?? "unknown"), copy \(pid)")
        }
    }
}
