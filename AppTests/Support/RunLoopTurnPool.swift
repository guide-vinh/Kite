import CoreFoundation
import Foundation

@_silgen_name("objc_autoreleasePoolPush")
private func autoreleasePoolPush() -> UnsafeMutableRawPointer?

@_silgen_name("objc_autoreleasePoolPop")
private func autoreleasePoolPop(_ token: UnsafeMutableRawPointer?)

/// Gives every main run-loop turn its own autorelease pool, as `-[NSApplication run]` gives each event in the app
/// (WINREL). Tests run nested in XCTest's synchronous wait, whose event loop pops no pool per turn: objects AppKit
/// autoreleases from run-loop observers and sources (`-[NSApplication updateWindows]` reads its weak window list every
/// turn, which retains and autoreleases each window) stay until the whole test run ends, so a closed window is never
/// deallocated while the test waits (hosted probe run 48748390683).
///
/// A pool is pushed at each run's entry and popped at its exit, and popped and pushed again just before the loop
/// sleeps, after every other observer: the same pairing a run loop's owner gives its turns.
@MainActor
final class RunLoopTurnPool {
    /// Open pool tokens, one slot per nested run of the main run loop (the run that installs the pool has no entry).
    private var slots: [UnsafeMutableRawPointer?] = [nil]
    private var observers: [CFRunLoopObserver] = []
    private var stopping = false

    /// After every other `beforeWaiting` and `exit` observer; before every `entry` one.
    private static let lastOrder = CFIndex.max
    private static let firstOrder = CFIndex.min

    /// Pools every main run-loop turn from the next one on.
    init() {
        add(.entry, order: Self.firstOrder) { $0.entered() }
        add(.beforeWaiting, order: Self.lastOrder) { $0.turnEnds() }
        add(.exit, order: Self.lastOrder) { $0.exited() }
    }

    /// `true` once `stop()` was called and every pool this object pushed has been popped.
    var isStopped: Bool {
        stopping && observers.isEmpty
    }

    /// Pushes no more pools; each open one is popped at its run's next turn end or exit, then the observers go.
    func stop() {
        stopping = true
        finishIfDone()
    }

    private func add(_ activity: CFRunLoopActivity, order: CFIndex, _ action: @escaping (RunLoopTurnPool) -> Void) {
        let observer = CFRunLoopObserverCreateWithHandler(kCFAllocatorDefault, activity.rawValue, true, order) {
            [weak self] _, _ in
            // The main run loop calls its observers on the main thread.
            MainActor.assumeIsolated {
                if let self {
                    action(self)
                }
            }
        }
        if let observer {
            CFRunLoopAddObserver(CFRunLoopGetMain(), observer, .commonModes)
            observers.append(observer)
        }
    }

    private func entered() {
        slots.append(stopping ? nil : autoreleasePoolPush())
    }

    private func turnEnds() {
        guard let last = slots.indices.last else { return }
        pop(slots[last])
        slots[last] = stopping ? nil : autoreleasePoolPush()
        finishIfDone()
    }

    private func exited() {
        guard !slots.isEmpty else { return }
        pop(slots.removeLast())
        finishIfDone()
    }

    private func pop(_ token: UnsafeMutableRawPointer?) {
        if let token {
            autoreleasePoolPop(token)
        }
    }

    private func finishIfDone() {
        guard stopping, slots.allSatisfy({ $0 == nil }) else { return }
        observers.forEach(CFRunLoopObserverInvalidate)
        observers = []
    }
}
