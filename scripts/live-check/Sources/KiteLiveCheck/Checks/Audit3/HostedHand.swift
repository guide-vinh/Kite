import ApplicationServices
import Carbon
import CoreGraphics
import LiveCheckCore

/// BASICS2: the hand of a person on a GitHub-hosted runner: keys and pointer events at the HID tap, for whatever app
/// is in front (no focus guard). Refuses anywhere else.
@MainActor
struct HostedHand {
    let gate: InputGate

    static let press: Duration = .milliseconds(40)
    static let rest: Duration = .milliseconds(150)
    static let dragSteps = 24

    func requireHosted() throws {
        guard InputGate.isHostedRunner, gate.mode == .classic else {
            throw InputGateError.needsIdle("real keys and pointer without the focus guard: hosted only")
        }
    }

    func key(_ stroke: KeyStroke) async throws {
        try await key(code: stroke.key.rawValue, flags: EventFlags.flags(for: stroke.modifiers))
        try gate.releaseModifiers(stroke.modifiers) // Else ⌘ stays held: w01's Dock click after ⌘M was a ⌘-click.
    }

    private func key(code: CGKeyCode, flags: CGEventFlags, text: String? = nil) async throws {
        try requireHosted()
        for isDown in [true, false] {
            guard let event = CGEvent(
                keyboardEventSource: CGEventSource(stateID: .hidSystemState), virtualKey: code, keyDown: isDown
            ) else { throw InputGateError.eventCreationFailed("key \(code)") }
            event.flags = flags.union(Self.arrowFlags(code))
            if let text {
                var units = Array(text.utf16)
                event.keyboardSetUnicodeString(stringLength: units.count, unicodeString: &units)
            }
            try gate.postHosted(event)
            try await Waiter.pause(.milliseconds(12))
        }
    }

    /// A keyboard sends arrows and the other navigation keys with these flags.
    private static func arrowFlags(_ code: CGKeyCode) -> CGEventFlags {
        switch code {
        case 0x7B, 0x7C, 0x7D, 0x7E: [.maskSecondaryFn, .maskNumericPad]
        case 0x73, 0x74, 0x75, 0x77, 0x79: .maskSecondaryFn
        default: []
        }
    }

    /// Types with the keys of a US keyboard (an input method sees real key codes); other characters go as text.
    func type(_ text: String) async throws {
        for character in text {
            if let (code, isShifted) = Self.keys[character] {
                try await key(code: code, flags: isShifted ? .maskShift : [])
            } else {
                try await key(code: 0, flags: [], text: String(character))
            }
            try await Waiter.pause(.milliseconds(25))
        }
    }

    private static let keys: [Character: (CGKeyCode, Bool)] = {
        let rows: [(String, String, [CGKeyCode])] = [
            ("asdfghzxcvbqweryt", "ASDFGHZXCVBQWERYT", [0, 1, 2, 3, 5, 4, 6, 7, 8, 9, 11, 12, 13, 14, 15, 16, 17]),
            ("1234567890-=", "!@#$%^&*()_+", [18, 19, 20, 21, 23, 22, 26, 28, 25, 29, 27, 24]),
            ("ouiplkjnm", "OUIPLKJNM", [31, 32, 34, 35, 37, 40, 38, 45, 46]),
            ("[];'\\,./`", "{}:\"|<>?~", [33, 30, 41, 39, 42, 43, 47, 44, 50]),
            (" \n\t", "", [49, 36, 48]),
        ]
        var keys: [Character: (CGKeyCode, Bool)] = [:]
        for (plain, shifted, codes) in rows {
            for (character, code) in zip(plain, codes) { keys[character] = (code, false) }
            for (character, code) in zip(shifted, codes) { keys[character] = (code, true) }
        }
        return keys
    }()

    // MARK: Pointer

    func mouse(
        _ type: CGEventType, at point: CGPoint, button: CGMouseButton = .left, count: Int = 1, flags: CGEventFlags = []
    ) throws {
        try requireHosted()
        guard let event = CGEvent(
            mouseEventSource: CGEventSource(stateID: .hidSystemState), mouseType: type, mouseCursorPosition: point,
            mouseButton: button
        ) else { throw InputGateError.eventCreationFailed("pointer") }
        event.setIntegerValueField(.mouseEventClickState, value: Int64(count))
        event.flags = flags
        try gate.postHosted(event)
    }

    func move(to point: CGPoint) async throws {
        try mouse(.mouseMoved, at: CGPoint(x: point.x - 3, y: point.y - 2))
        try await Waiter.pause(Self.press)
        try mouse(.mouseMoved, at: point)
        try await Waiter.pause(Self.rest)
    }

    func click(at point: CGPoint, button: CGMouseButton = .left, count: Int = 1, modifiers: KeyModifiers = []) async throws {
        let (down, up): (CGEventType, CGEventType) = switch button {
        case .left: (.leftMouseDown, .leftMouseUp)
        case .right: (.rightMouseDown, .rightMouseUp)
        default: (.otherMouseDown, .otherMouseUp)
        }
        try await move(to: point)
        let flags = EventFlags.flags(for: modifiers)
        for index in 1 ... max(count, 1) {
            try mouse(down, at: point, button: button, count: index, flags: flags)
            try await Waiter.pause(Self.press)
            try mouse(up, at: point, button: button, count: index, flags: flags)
            try await Waiter.pause(Self.press)
        }
        try gate.releaseModifiers(modifiers)
    }

    func drag(from start: CGPoint, to end: CGPoint, modifiers: KeyModifiers = [], hold: Duration = rest) async throws {
        let flags = EventFlags.flags(for: modifiers)
        try await move(to: start)
        try mouse(.leftMouseDown, at: start, flags: flags)
        try await Waiter.pause(hold)
        for step in 1 ... Self.dragSteps {
            let part = CGFloat(step) / CGFloat(Self.dragSteps)
            let point = CGPoint(x: start.x + (end.x - start.x) * part, y: start.y + (end.y - start.y) * part)
            try mouse(.leftMouseDragged, at: point, flags: flags)
            try await Waiter.pause(.milliseconds(20))
        }
        try await Waiter.pause(hold)
        try mouse(.leftMouseUp, at: end, flags: flags)
    }

    func wheel(lines: Int32, at point: CGPoint) async throws {
        try requireHosted()
        try await move(to: point)
        for _ in 0 ..< abs(lines) {
            guard let event = CGEvent(
                scrollWheelEvent2Source: nil, units: .line, wheelCount: 1, wheel1: lines > 0 ? 1 : -1, wheel2: 0, wheel3: 0
            ) else { throw InputGateError.eventCreationFailed("wheel") }
            try gate.postHosted(event)
            try await Waiter.pause(.milliseconds(25))
        }
    }

    // MARK: Input source

    /// Enables and selects an input source by its id; the id in use afterwards.
    func selectInputSource(_ id: String) throws -> String {
        try requireHosted()
        let filter = [kTISPropertyInputSourceID as String: id] as CFDictionary
        let found = TISCreateInputSourceList(filter, true)?.takeRetainedValue() as? [TISInputSource] ?? []
        guard let source = found.first else { return "no input source \(id)" }
        let enabled = TISEnableInputSource(source)
        let selected = TISSelectInputSource(source)
        guard let now = TISCopyCurrentKeyboardInputSource()?.takeRetainedValue(),
              let pointer = TISGetInputSourceProperty(now, kTISPropertyInputSourceID)
        else { return "enable \(enabled), select \(selected), current unknown" }
        let current = Unmanaged<CFString>.fromOpaque(pointer).takeUnretainedValue() as String
        return "enable \(enabled), select \(selected), current \(current)"
    }
}
