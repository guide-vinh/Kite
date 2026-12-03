import ApplicationServices
import CoreGraphics
import Foundation
import LiveCheckCore

/// The ONLY way the harness sends input to anything. Before every single event it asks `FocusGuard` whether the
/// copy is frontmost and throws `.focusLost` / `.runAborted` otherwise (`.screenLocked`, no loss counted, while the
/// screen is locked). Key and mouse events are posted to the copy's
/// PID (`postToPid`), never globally; Accessibility actions only on elements of the copy's PID. One exception
/// (HARNESS2): the copy's own open-panel service instance (`OpenPanelServiceLocator`), which serves the open panel's
/// file browser and Go to sheet, may get key events and Accessibility actions too. No other file may call
/// `CGEvent…post`, `AXUIElementPerformAction` or `AXUIElementSetAttributeValue` (enforced by `InputGateUsageTests`).
@MainActor
final class InputGate {
    private(set) var pid: pid_t
    let identity: CopyIdentity
    private let frontmost: FrontmostAppReader
    private let console: Console
    private(set) var focusGuard: FocusGuard
    /// Focus-safe mode: a copy that is not frontmost refuses the event with `.needsFocus` (no loss counted).
    let mode: RunMode
    /// Focus-safe mode: events refused because the copy was not frontmost, over the run. `CheckRunner` turns a check
    /// with a refusal into QUEUED even when its own code caught the error, since its verdict lacks those steps.
    private(set) var focusRefusals = 0

    init(pid: pid_t, identity: CopyIdentity, console: Console, mode: RunMode = .classic) {
        self.mode = mode
        self.pid = pid
        self.identity = identity
        self.console = console
        frontmost = FrontmostAppReader(identity: identity)
        focusGuard = FocusGuard(identity: identity)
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

    /// Presses the menu item at a title path of the copy's menu bar, e.g. `["File", "New AI Session"]`.
    func pressMenuItem(_ path: [String]) throws {
        guard let item = AXSearch.menuItem(path: path, in: .application(pid: pid)) else {
            throw InputGateError.menuItemNotFound(path)
        }
        try press(item)
    }

    func perform(_ action: String, on element: AXElement) throws {
        try requireCopy(element)
        try checkFocus()
        let result = AXUIElementPerformAction(element.raw, action as CFString)
        guard result == .success
        else { throw InputGateError.accessibilityFailed(action: action, code: result.rawValue) }
    }

    /// Sets a text field's value (`AXValue`); the way settings text goes in (never the pasteboard).
    func setValue(_ text: String, on element: AXElement) throws {
        try setAttribute(kAXValueAttribute, to: text as CFString, on: element)
    }

    func setAttribute(_ name: String, to value: CFTypeRef, on element: AXElement) throws {
        try requireCopy(element)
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
        for keyDown in [true, false] {
            guard let event = CGEvent(keyboardEventSource: nil, virtualKey: stroke.key.rawValue, keyDown: keyDown)
            else { throw InputGateError.eventCreationFailed("\(stroke)") }
            event.flags = EventFlags.flags(for: stroke.modifiers)
            try post(event)
        }
    }

    /// Types a Unicode string, one key event pair per UTF-16 unit, with `Timing.keyEventGap` between them.
    func type(_ text: String) async throws {
        for unit in text.utf16 {
            for keyDown in [true, false] {
                guard let event = CGEvent(keyboardEventSource: nil, virtualKey: 0, keyDown: keyDown) else {
                    throw InputGateError.eventCreationFailed("text")
                }
                var character = unit
                event.keyboardSetUnicodeString(stringLength: 1, unicodeString: &character)
                try post(event)
            }
            try await Waiter.pause(Timing.keyEventGap)
        }
    }

    /// HARNESS2: a key stroke posted to the copy's own open-panel service instance (checked again here, so no other
    /// process gets it), with the same focus check before each event.
    func sendToPanelService(_ stroke: KeyStroke, servicePID: pid_t) async throws {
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
        guard let event = CGEvent(
            scrollWheelEvent2Source: nil, units: .line, wheelCount: 1, wheel1: lines, wheel2: 0, wheel3: 0
        ) else { throw InputGateError.eventCreationFailed("scroll") }
        event.location = point
        try post(event)
    }

    // MARK: Guarding

    private func post(_ event: CGEvent) throws {
        try checkFocus()
        event.postToPid(pid)
    }

    private func checkFocus() throws {
        guard SessionReader.current().isUsable else {
            console.line("input refused: \(SessionLockState.lockedReason)")
            throw InputGateError.screenLocked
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

    private func requireCopy(_ element: AXElement) throws {
        guard let owner = element.pid,
              owner == pid || OpenPanelServiceLocator.isCopysService(owner, copy: pid)
        else {
            throw InputGateError
                .elementNotInCopy("element pid \(element.pid.map(String.init) ?? "unknown"), copy \(pid)")
        }
    }
}

/// A drag with the real pointer (DRAGTABS `DT.move`): an AppKit drag-and-drop session follows the HID pointer, so a
/// PID-posted drag (`drag(from:to:steps:)`) cannot start one. Allowed only by `PointerDragPolicy`: the Mac idle
/// `Timing.pointerDragMinimumIdle` and the copy's windows under both ends. Every event passes the focus guard first;
/// the drag stops (mouse-up where the cursor is) as soon as the cursor is not where the drag put it, and the cursor
/// is put back where it was at the end.
extension InputGate {
    /// Why a pointer drag between `start` and `end` (global top-left coordinates) may not run now, or `nil`.
    func pointerDragRefusal(from start: CGPoint, to end: CGPoint) -> String? {
        PointerDragPolicy.refusal(
            idleSeconds: Self.idleSeconds(), startOwner: Self.windowOwner(at: start),
            endOwner: Self.windowOwner(at: end), copy: pid
        )
    }

    /// Drags with the real pointer from `start` to `end` in `steps` moves (global top-left coordinates). Call only
    /// after `pointerDragRefusal` returned `nil`.
    func pointerDrag(from start: CGPoint, to end: CGPoint, steps: Int) async throws {
        let home = CGEvent(source: nil)?.location
        defer {
            if let home {
                CGWarpMouseCursorPosition(home)
            }
        }
        var last = start
        for step in DragPath.events(from: start, to: end, steps: steps) {
            try checkFocus()
            if step.phase != .down, let now = CGEvent(source: nil)?.location,
               PointerDragPolicy.wasTaken(expected: last, actual: now) {
                try postPointer(.leftMouseUp, at: now)
                throw InputGateError.pointerTaken("the cursor moved to \(now) away from \(last)")
            }
            let type: CGEventType = switch step.phase {
            case .down: .leftMouseDown
            case .dragged: .leftMouseDragged
            case .up: .leftMouseUp
            }
            if step.phase == .up {
                try await Waiter.pause(Timing.pointerDragHold)
            }
            try postPointer(type, at: step.point)
            last = step.point
            try await Waiter.pause(step.phase == .down ? Timing.pointerDragHold : Timing.pointerDragEventGap)
        }
    }

    private func postPointer(_ type: CGEventType, at point: CGPoint) throws {
        guard let event = CGEvent(
            mouseEventSource: nil, mouseType: type, mouseCursorPosition: point, mouseButton: .left
        ) else { throw InputGateError.eventCreationFailed("pointer drag") }
        event.post(tap: .cghidEventTap)
    }

    /// Seconds since the last input event of the session (keyboard, mouse, trackpad).
    private static func idleSeconds() -> Double {
        guard let anyInput = CGEventType(rawValue: ~0) else { return 0 }
        return CGEventSource.secondsSinceLastEventType(.combinedSessionState, eventType: anyInput)
    }

    /// The PID owning the frontmost normal window under `point` (global top-left coordinates), if any.
    private static func windowOwner(at point: CGPoint) -> Int32? {
        let options: CGWindowListOption = [.optionOnScreenOnly, .excludeDesktopElements]
        guard let windows = CGWindowListCopyWindowInfo(options, kCGNullWindowID) as? [[String: Any]] else {
            return nil
        }
        for window in windows {
            guard (window[kCGWindowLayer as String] as? Int) == 0,
                  let bounds = window[kCGWindowBounds as String] as? [String: CGFloat],
                  let frame = CGRect(dictionaryRepresentation: bounds as CFDictionary),
                  frame.contains(point)
            else { continue }
            return window[kCGWindowOwnerPID as String] as? Int32
        }
        return nil
    }
}
