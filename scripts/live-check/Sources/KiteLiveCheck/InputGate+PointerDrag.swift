import ApplicationServices
import CoreGraphics
import Foundation
import LiveCheckCore

/// A drag with the real pointer (DRAGTABS `DT.move`): an AppKit drag-and-drop session follows the HID pointer, so a
/// PID-posted drag (`drag(from:to:steps:)`) cannot start one. Allowed only by `PointerDragPolicy`: the Mac idle
/// `Timing.pointerDragMinimumIdle` and the copy's windows under both ends. Every event passes the focus guard first;
/// the drag stops (mouse-up where the cursor is) as soon as the cursor is not where the drag put it, and the cursor
/// is put back where it was at the end.
extension InputGate {
    /// Why a pointer drag between `start` and `end` (global top-left coordinates) may not run now, or `nil`.
    /// Background mode (LIVEFREE): always refused "needs idle", a real-pointer drag moves the person's cursor.
    func pointerDragRefusal(
        from start: CGPoint, to end: CGPoint, minimumIdle: Duration = Timing.pointerDragMinimumIdle
    ) -> String? {
        if mode == .background {
            return BackgroundInput.needsIdleReason(.pointer("real-pointer drag"))
        }
        return PointerDragPolicy.refusal(
            idleSeconds: Self.idleSeconds(), startOwner: Self.windowOwner(at: start),
            endOwner: Self.windowOwner(at: end), copy: pid, minimumIdle: minimumIdle
        )
    }

    /// Drags with the real pointer from `start` to `end` in `steps` moves (global top-left coordinates). Call only
    /// after `pointerDragRefusal` returned `nil`. Before the release the pointer rests at `end` for `hold`, then
    /// `whileHolding` runs (SP.edge captures the drop highlight), then the cursor is checked once more.
    func pointerDrag(
        from start: CGPoint, by middle: CGPoint? = nil, to end: CGPoint, steps: Int,
        hold: Duration = Timing.pointerDragHold,
        whileHolding: (@MainActor () async -> Void)? = nil
    ) async throws {
        let home = CGEvent(source: nil)?.location
        defer {
            if let home {
                warpCursor(home)
            }
        }
        var last = start
        let path = middle.map { DragPath.events(from: start, by: $0, to: end, steps: steps) }
            ?? DragPath.events(from: start, to: end, steps: steps)
        for step in path {
            if step.phase == .up {
                try await Waiter.pause(hold)
                await whileHolding?()
            }
            try checkFocus()
            if step.phase != .down, let now = CGEvent(source: nil)?.location,
               PointerDragPolicy.wasTaken(expected: last, actual: now)
            {
                try postPointer(.leftMouseUp, at: now)
                throw InputGateError.pointerTaken("the cursor moved to \(now) away from \(last)")
            }
            let type: CGEventType = switch step.phase {
            case .down: .leftMouseDown
            case .dragged: .leftMouseDragged
            case .up: .leftMouseUp
            }
            try postDragPointer(type, at: step.point, from: last)
            last = step.point
            try await Waiter.pause(step.phase == .down ? Timing.pointerDragHold : Timing.pointerDragEventGap)
        }
    }

    /// Seconds since the last input event of the session (keyboard, mouse, trackpad).
    private static func idleSeconds() -> Double {
        guard let anyInput = CGEventType(rawValue: ~0) else { return 0 }
        return CGEventSource.secondsSinceLastEventType(.combinedSessionState, eventType: anyInput)
    }

    /// The PID owning the frontmost normal window under `point` (global top-left coordinates), if any.
    static func windowOwner(at point: CGPoint) -> Int32? {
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
