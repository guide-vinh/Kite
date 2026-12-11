import AppKit
import Foundation
import os

/// WINREL probe only (never merged): records every `autorelease` of one `KeyAppearanceWindow` with its call stack, and
/// counts the app-defined events the main run loop dequeues.
enum AutoreleaseProbe {
    struct State {
        var recording = false
        var target: UInt?
        var stacks: [(address: UInt, symbols: [String])] = []
        var posted = 0
        var dequeued = 0
        var beforeClose = 0
    }

    static let state = OSAllocatedUnfairLock(initialState: State())
    private static let installed: Bool = install()

    /// Installs the swizzle once, resets the counters and records every `KeyAppearanceWindow` autorelease from now on.
    static func start() {
        _ = installed
        state.withLock { $0 = State(recording: true) }
    }

    /// Names the window under test (the report marks its stacks).
    @MainActor
    static func target(_ window: NSWindow) {
        let address = UInt(bitPattern: Unmanaged.passUnretained(window).toOpaque())
        state.withLock { $0.target = address }
    }

    /// Marks the close: stacks recorded so far came before it.
    static func markClose() {
        state.withLock { $0.beforeClose = $0.stacks.count }
    }

    /// Posts one app-defined event at the end of the queue.
    @MainActor
    static func postEvent() {
        guard let event = NSEvent.otherEvent(
            with: .applicationDefined, location: .zero, modifierFlags: [], timestamp: 0, windowNumber: 0,
            context: nil, subtype: 0, data1: 0, data2: 0
        ) else { return }
        NSApp.postEvent(event, atStart: false)
        state.withLock { $0.posted += 1 }
    }

    /// Stops recording and returns a report: counts, then each stack, marking the observer callouts.
    static func report() -> String {
        let snapshot = state.withLock { current -> State in
            let copy = current
            current.recording = false
            return copy
        }
        let marker = "__CFRUNLOOP_IS_CALLING_OUT_TO_AN_OBSERVER_CALLBACK_FUNCTION__"
        let mine = snapshot.stacks.filter { $0.address == snapshot.target }
        let fromObserver = mine.filter { $0.symbols.contains { $0.contains(marker) } }.count
        var lines = [
            "WINREL autoreleases: \(snapshot.stacks.count) of any key window, \(mine.count) of the target "
                + "(\(snapshot.beforeClose) of any before the close), target from an observer callout: \(fromObserver); "
                + "events posted \(snapshot.posted), dequeued \(snapshot.dequeued)"
        ]
        for (index, stack) in snapshot.stacks.enumerated() {
            let when = index < snapshot.beforeClose ? "before close" : "after close"
            let whose = stack.address == snapshot.target ? "target" : "other window"
            lines.append("WINREL stack \(index) (\(when), \(whose)):")
            lines += stack.symbols.map { "WINREL   \($0)" }
        }
        return lines.joined(separator: "\n")
    }

    private static func install() -> Bool {
        let selector = NSSelectorFromString("autorelease")
        guard let inherited = class_getMethodImplementation(NSWindow.self, selector) else { return false }
        typealias Autorelease = @convention(c) (UnsafeMutableRawPointer, Selector) -> UnsafeMutableRawPointer
        let original = unsafeBitCast(inherited, to: Autorelease.self)
        let block: @convention(block) (UnsafeMutableRawPointer) -> UnsafeMutableRawPointer = { object in
            let address = UInt(bitPattern: object)
            if state.withLock({ $0.recording }) {
                let stack = Thread.callStackSymbols
                state.withLock { $0.stacks.append((address, stack)) }
            }
            return original(object, selector)
        }
        class_replaceMethod(KeyAppearanceWindow.self, selector, imp_implementationWithBlock(block), "@@:")
        _ = NSEvent.addLocalMonitorForEvents(matching: .applicationDefined) { event in
            state.withLock { $0.dequeued += 1 }
            return event
        }
        return true
    }
}
