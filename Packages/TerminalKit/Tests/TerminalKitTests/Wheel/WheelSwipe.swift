import AppKit
import CoreGraphics

/// A trackpad swipe as the system sends it (brief KX-07): precise point deltas, `phase` began / changed … / ended,
/// then `momentumPhase` began / changed … / ended with decaying deltas, grouped into display frames of 3 to 8 events
/// each (the trackpad's event rate is several times the display's). Built as real `NSEvent`s from `CGEvent`s; never
/// posted to the system.
struct WheelSwipe {
    /// Points per event while the fingers move.
    static let fingerDelta = 14.0
    static let fingerEvents = 36
    /// Momentum starts at `momentumStart` points per event and decays by `momentumDecay` each event down to 1 point.
    static let momentumStart = 60.0
    static let momentumDecay = 0.96
    static let momentumEnd = 1.0
    /// Events per display frame, cycled.
    static let eventsPerFrame = [3, 5, 8, 4, 6, 7]

    // CGScrollPhase and CGMomentumScrollPhase raw values.
    private static let phaseBegan: Int64 = 1
    private static let phaseChanged: Int64 = 2
    private static let phaseEnded: Int64 = 4
    private static let momentumBegin: Int64 = 1
    private static let momentumContinue: Int64 = 2
    private static let momentumFinish: Int64 = 3

    /// The events, frame by frame.
    let frames: [[NSEvent]]

    var eventCount: Int {
        frames.map(\.count).reduce(0, +)
    }

    /// The sum of the events' vertical deltas, points.
    let totalDelta: Double

    /// - Parameter direction: +1 scrolls toward older lines (content moves down), −1 toward the live bottom.
    init(direction: Double) {
        var events: [(delta: Double, phase: Int64, momentum: Int64)] = []
        events.append((Self.fingerDelta, Self.phaseBegan, 0))
        for _ in 1 ..< Self.fingerEvents {
            events.append((Self.fingerDelta, Self.phaseChanged, 0))
        }
        events.append((0, Self.phaseEnded, 0))
        var delta = Self.momentumStart
        events.append((delta, 0, Self.momentumBegin))
        while delta > Self.momentumEnd {
            delta *= Self.momentumDecay
            events.append((max(delta, Self.momentumEnd), 0, Self.momentumContinue))
        }
        events.append((0, 0, Self.momentumFinish))
        // A trackpad's point deltas are whole points (`scrollingDeltaY` drops a fraction).
        events = events.map { ($0.delta.rounded(), $0.phase, $0.momentum) }
        totalDelta = events.map(\.delta).reduce(0, +) * direction
        let built = events.compactMap {
            Self.event(deltaY: $0.delta * direction, phase: $0.phase, momentum: $0.momentum)
        }
        frames = Self.grouped(built)
    }

    private static func grouped(_ events: [NSEvent]) -> [[NSEvent]] {
        var frames: [[NSEvent]] = []
        var index = 0
        var cycle = 0
        while index < events.count {
            let count = eventsPerFrame[cycle % eventsPerFrame.count]
            frames.append(Array(events[index ..< min(events.count, index + count)]))
            index += count
            cycle += 1
        }
        return frames
    }

    /// A continuous (trackpad) scroll event of `deltaY` points.
    static func event(deltaY: Double, phase: Int64, momentum: Int64) -> NSEvent? {
        guard let event = CGEvent(
            scrollWheelEvent2Source: nil, units: .pixel, wheelCount: 2, wheel1: Int32(deltaY.rounded()), wheel2: 0,
            wheel3: 0
        ) else {
            return nil
        }
        event.setIntegerValueField(.scrollWheelEventIsContinuous, value: 1)
        event.setIntegerValueField(.scrollWheelEventScrollPhase, value: phase)
        event.setIntegerValueField(.scrollWheelEventMomentumPhase, value: momentum)
        event.setDoubleValueField(.scrollWheelEventPointDeltaAxis1, value: deltaY)
        event.setDoubleValueField(.scrollWheelEventFixedPtDeltaAxis1, value: deltaY)
        return NSEvent(cgEvent: event)
    }
}
