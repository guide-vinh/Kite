import AppKit
import TerminalCore
@testable import TerminalKit
import Testing

/// KX-PW: every printable key of a US/ABC layout, in each shape an event-tap typing app may hand the app (AppKit
/// event; `CGEvent` with the Unicode string at its real key code; a synthetic key-code-0 event), sends the key's text
/// on the Kite engine and the same bytes as SwiftTerm. A `CGEvent` WITHOUT the string is not a shape: converted in
/// process it is swallowed by the input context on both engines alike (step 10 harness limit, re-measured in KX-PW).
@MainActor
@Suite(.mainActorHeavy)
struct EventShapeParityTests {
    enum Shape: String, CaseIterable, Sendable {
        case appKit, cgWithString, cgSynthetic
    }

    static let leftShiftDevice: UInt64 = 0x2

    static func event(_ shape: Shape, code: UInt16, text: String, shifted: Bool, window: NSWindow) throws -> NSEvent {
        let flags: NSEvent.ModifierFlags = shifted
            ? NSEvent.ModifierFlags(rawValue: NSEvent.ModifierFlags.shift.rawValue | UInt(leftShiftDevice)) : []
        if shape == .appKit {
            return try #require(NSEvent.keyEvent(
                with: .keyDown, location: .zero, modifierFlags: flags,
                timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: window.windowNumber, context: nil,
                characters: text, charactersIgnoringModifiers: text.lowercased(), isARepeat: false, keyCode: code
            ))
        }
        let cgEvent = try #require(CGEvent(
            keyboardEventSource: nil, virtualKey: shape == .cgSynthetic ? 0 : code, keyDown: true
        ))
        let units = Array(text.utf16)
        cgEvent.keyboardSetUnicodeString(stringLength: units.count, unicodeString: units)
        cgEvent.flags = shifted ? CGEventFlags(rawValue: CGEventFlags.maskShift.rawValue | leftShiftDevice) : []
        return try #require(NSEvent(cgEvent: cgEvent))
    }

    @Test(arguments: Shape.allCases, [false, true])
    func everyPrintableKeyMatchesItsTextAndSwiftTerm(shape: Shape, shifted: Bool) throws {
        var mismatches: [String] = []
        for (code, text, _) in GridPrintableKeysTests.typed(shifted) {
            let kite = try GridInputHarness()
            try kite.view.keyDown(with: Self.event(
                shape,
                code: code,
                text: text,
                shifted: shifted,
                window: kite.window
            ))
            let swiftTerm = try TerminalInputHarness(mode: .legacy)
            try swiftTerm.view.keyDown(
                with: Self.event(shape, code: code, text: text, shifted: shifted, window: swiftTerm.window)
            )
            if kite.bytes != Array(text.utf8) || kite.bytes != swiftTerm.bytes {
                mismatches.append("\(code) \(text.debugDescription): kite \(kite.bytes) swiftTerm \(swiftTerm.bytes)")
            }
        }
        #expect(mismatches.isEmpty, "\(mismatches.joined(separator: "\n"))")
    }
}
