import AppKit
import CoreGraphics
import Foundation
import UX1CheckCore

/// Thrown before an event is sent when the guard refuses it: the check stops, nothing is retried blindly.
struct FocusLost: Error, CustomStringConvertible {
    let description: String
}

/// Every synthetic event of the run goes through here, and the guard runs before EACH one (brief LC1): keys are
/// posted to the copy's PID; pointer moves and clicks go through the HID tap (hover and hit-testing need the real
/// pointer), each after checking that the window under the point is the copy's.
@MainActor
final class GuardedInput {
    var frontGuard: FrontmostGuard
    private(set) var eventsSent = 0

    init(frontGuard: FrontmostGuard) {
        self.frontGuard = frontGuard
    }

    func check(point: CGPoint? = nil) throws(FocusLost) {
        let front = NSWorkspace.shared.frontmostApplication
        let topmost: Int32?? = point.map { ScreenWindow.topmostOwner(at: $0, in: Screens.windows()) }
        switch frontGuard.decide(
            frontPID: front?.processIdentifier, frontBundleID: front?.bundleIdentifier, topmostPIDAtPoint: topmost
        ) {
        case .allow: return
        case let .frontmostIsNotCopy(why), let .pointNotOnCopy(why): throw FocusLost(description: why)
        }
    }

    func move(to point: CGPoint) throws(FocusLost) {
        try check(point: point)
        post(CGEvent(mouseEventSource: nil, mouseType: .mouseMoved, mouseCursorPosition: point, mouseButton: .left))
    }

    func click(at point: CGPoint) throws(FocusLost) {
        for type in [CGEventType.leftMouseDown, .leftMouseUp] {
            try check(point: point)
            let event = CGEvent(mouseEventSource: nil, mouseType: type, mouseCursorPosition: point, mouseButton: .left)
            event?.setIntegerValueField(.mouseEventClickState, value: 1)
            post(event)
        }
    }

    /// Two clicks at one point within the double-click interval (click states 1 then 2), each event guarded.
    func doubleClick(at point: CGPoint) throws(FocusLost) {
        for state in [Int64(1), 2] {
            for type in [CGEventType.leftMouseDown, .leftMouseUp] {
                try check(point: point)
                let event = CGEvent(
                    mouseEventSource: nil,
                    mouseType: type,
                    mouseCursorPosition: point,
                    mouseButton: .left
                )
                event?.setIntegerValueField(.mouseEventClickState, value: state)
                post(event)
            }
        }
    }

    /// Wheel scroll at the point (lines; negative = content moves up).
    func scroll(at point: CGPoint, lines: Int32) throws(FocusLost) {
        try move(to: point)
        try check(point: point)
        post(CGEvent(scrollWheelEvent2Source: nil, units: .line, wheelCount: 1, wheel1: lines, wheel2: 0, wheel3: 0))
    }

    func key(_ chord: KeyChord, pid: Int32) throws(FocusLost) {
        var flags = CGEventFlags()
        if chord.command {
            flags.insert(.maskCommand)
        }
        if chord.shift {
            flags.insert(.maskShift)
        }
        if chord.option {
            flags.insert(.maskAlternate)
        }
        if chord.control {
            flags.insert(.maskControl)
        }
        for down in [true, false] {
            try check()
            let event = CGEvent(keyboardEventSource: nil, virtualKey: chord.keyCode, keyDown: down)
            event?.flags = flags
            postToPid(event, pid: pid)
        }
    }

    func type(_ text: String, pid: Int32) throws(FocusLost) {
        for character in text {
            // The ANSI key code where there is one (terminals read it), and the character itself.
            let code = KeyChord.keyCode(for: String(character)) ?? 0
            var units = Array(String(character).utf16)
            for down in [true, false] {
                try check()
                let event = CGEvent(keyboardEventSource: nil, virtualKey: code, keyDown: down)
                event?.keyboardSetUnicodeString(stringLength: units.count, unicodeString: &units)
                postToPid(event, pid: pid)
            }
        }
    }

    private func post(_ event: CGEvent?) {
        event?.post(tap: .cghidEventTap)
        eventsSent += 1
    }

    private func postToPid(_ event: CGEvent?, pid: Int32) {
        event?.postToPid(pid)
        eventsSent += 1
    }
}
