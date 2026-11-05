import AppKit
import QuartzCore

/// Drives one step per display refresh of a window (its `CADisplayLink`) and records, per frame, the interval between
/// refreshes (missed refreshes show as longer intervals) and the main-thread work of the step: the step itself plus a
/// forced layout, display and Core Animation commit of the window. Opt-in performance evidence only
/// (`ShellFramePerformanceTests`); it measures what the app process does per frame, not the window server's
/// compositing (see `WindowServerCPU` for that).
@MainActor
final class FrameTimeRecorder: NSObject {
    /// Per-frame values in milliseconds.
    struct Samples {
        var intervals: [Double] = []
        var work: [Double] = []
    }

    private static let millisecondsPerSecond = 1000.0

    private let window: NSWindow
    private let frames: Int
    private let step: @MainActor (Int) -> Void
    private var samples = Samples()
    private var frame = 0
    private var lastTimestamp: CFTimeInterval?
    private var link: CADisplayLink?
    private var continuation: CheckedContinuation<Samples, Never>?

    init(window: NSWindow, frames: Int, step: @escaping @MainActor (Int) -> Void) {
        self.window = window
        self.frames = frames
        self.step = step
    }

    /// Runs `frames` steps, one per refresh, and returns their samples.
    func run() async -> Samples {
        guard let view = window.contentView else {
            return samples
        }
        return await withCheckedContinuation { continuation in
            self.continuation = continuation
            let link = view.displayLink(target: self, selector: #selector(tick(_:)))
            self.link = link
            link.add(to: .main, forMode: .common)
        }
    }

    @objc private func tick(_ link: CADisplayLink) {
        if let lastTimestamp {
            samples.intervals.append((link.timestamp - lastTimestamp) * Self.millisecondsPerSecond)
        }
        lastTimestamp = link.timestamp
        let start = CACurrentMediaTime()
        step(frame)
        window.layoutIfNeeded()
        window.displayIfNeeded()
        CATransaction.flush()
        samples.work.append((CACurrentMediaTime() - start) * Self.millisecondsPerSecond)
        frame += 1
        if frame >= frames {
            link.invalidate()
            self.link = nil
            continuation?.resume(returning: samples)
            continuation = nil
        }
    }
}
