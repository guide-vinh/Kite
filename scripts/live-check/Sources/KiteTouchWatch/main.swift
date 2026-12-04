import CoreGraphics
import Foundation
import LiveCheckCore

/// IDLEWIN: `kite-touch-watch [--no-pointer]` reads the HID system state and the cursor every `pollInterval` and exits
/// with `touchedStatus`, the reason on standard output, as soon as the person touches the Mac (`TouchWatchPolicy`).
/// It sends no event and reads nothing else. `--no-pointer`: keys only (while DT.pointer moves the real cursor).
enum TouchWatch {
    static let pollInterval: Duration = .milliseconds(200)
    static let touchedStatus: Int32 = 10
    static let kinds: [String: CGEventType] = [
        "key": .keyDown, "modifier key": .flagsChanged, "mouse down": .leftMouseDown,
        "right mouse down": .rightMouseDown, "scroll": .scrollWheel,
    ]

    static func cursor() -> (x: Double, y: Double) {
        let point = CGEvent(source: nil)?.location ?? .zero
        return (Double(point.x), Double(point.y))
    }

    static func sample(since start: ContinuousClock.Instant) -> TouchWatchPolicy.Sample {
        let elapsed = start.duration(to: .now)
        let seconds = Double(elapsed.components.seconds) + Double(elapsed.components.attoseconds) / 1e18
        let last = kinds.mapValues { CGEventSource.secondsSinceLastEventType(.hidSystemState, eventType: $0) }
        return TouchWatchPolicy.Sample(secondsSinceStart: seconds, cursor: cursor(), secondsSinceLast: last)
    }

    static func write(_ line: String) {
        FileHandle.standardOutput.write(Data((line + "\n").utf8))
    }

    static func run() async {
        let policy = TouchWatchPolicy(
            watchesPointer: !CommandLine.arguments.contains("--no-pointer"), startCursor: cursor()
        )
        let start = ContinuousClock.now
        write("touch watch started (pointer guard \(policy.watchesPointer ? "on" : "off"))")
        while true {
            if let reason = policy.touch(in: sample(since: start)) {
                write("touched: \(reason)")
                exit(touchedStatus)
            }
            // try?: a cancelled sleep only shortens one poll.
            try? await Task.sleep(for: pollInterval)
        }
    }
}

await TouchWatch.run()
