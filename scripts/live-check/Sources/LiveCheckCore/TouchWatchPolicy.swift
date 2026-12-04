import Foundation

/// IDLEWIN: whether the person touched the Mac since the touch watch (`kite-touch-watch`) started. A sample holds the
/// cursor position and, per kind of hardware event, the seconds since the last one (the HID system state, which the
/// harness's PID-posted events do not change). An event kind counts only when its last event is newer than the start
/// (seconds since it < seconds since the start, less `slack`). The cursor guard is off while the harness itself moves
/// the real cursor (DT.pointer, whose drags stop on their own when the cursor is taken).
public struct TouchWatchPolicy: Sendable, Equatable {
    public struct Sample: Sendable, Equatable {
        public let secondsSinceStart: Double
        public let cursor: (x: Double, y: Double)
        /// Event kind (e.g. "key", "mouse down") → seconds since the last such hardware event.
        public let secondsSinceLast: [String: Double]

        public init(secondsSinceStart: Double, cursor: (x: Double, y: Double), secondsSinceLast: [String: Double]) {
            self.secondsSinceStart = secondsSinceStart
            self.cursor = cursor
            self.secondsSinceLast = secondsSinceLast
        }

        public static func == (lhs: Sample, rhs: Sample) -> Bool {
            lhs.secondsSinceStart == rhs.secondsSinceStart && lhs.cursor == rhs.cursor
                && lhs.secondsSinceLast == rhs.secondsSinceLast
        }
    }

    /// Kinds always watched (keys, modifier keys) and the pointer kinds watched with the cursor guard.
    public static let keyKinds = ["key", "modifier key"]
    public static let pointerKinds = ["mouse down", "right mouse down", "scroll"]
    /// Cursor movement (points) that counts as a touch; and the clock slack between the two readings.
    public static let cursorTolerance = 2.0
    public static let slack = 0.3

    public let watchesPointer: Bool
    public let startCursor: (x: Double, y: Double)

    public init(watchesPointer: Bool, startCursor: (x: Double, y: Double)) {
        self.watchesPointer = watchesPointer
        self.startCursor = startCursor
    }

    public static func == (lhs: TouchWatchPolicy, rhs: TouchWatchPolicy) -> Bool {
        lhs.watchesPointer == rhs.watchesPointer && lhs.startCursor == rhs.startCursor
    }

    /// `nil` while untouched; else what the person did.
    public func touch(in sample: Sample) -> String? {
        let kinds = Self.keyKinds + (watchesPointer ? Self.pointerKinds : [])
        for kind in kinds {
            if let since = sample.secondsSinceLast[kind], since + Self.slack < sample.secondsSinceStart {
                return "the person touched the Mac: a \(kind) event \(Self.format(since)) s ago"
            }
        }
        guard watchesPointer else { return nil }
        let moved = hypot(sample.cursor.x - startCursor.x, sample.cursor.y - startCursor.y)
        if moved > Self.cursorTolerance {
            return "the person touched the Mac: the cursor moved \(Self.format(moved)) pt"
        }
        return nil
    }

    private static func format(_ value: Double) -> String {
        String(format: "%.1f", value)
    }
}
