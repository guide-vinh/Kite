import AppKit
import ApplicationServices
import Foundation
import LiveCheckCore

/// FOLDERLINK: folder paths in the terminal and the Finder windows they open. GitHub-hosted runner only.
///
///     termdoubleclick <text> (a real double click, 100 ms between the clicks) | termdrag <text> (a real drag over it)
///     expect-selected <text> | expect-selected
///         (a terminal's selected text holds it; without text: nothing is selected)
///     expect-finder <title> | expect-no-finder (a Finder window so titled; Finder has no window, after the wait)
///     expect-finder-item <name> (a selected item of a Finder window)
///     closefinder (every Finder window, then the copy in front); expect-sh is in `+Basics`
extension Audit3Steps {
    /// Longer than the double-click time a clicked folder waits for, and Finder's start.
    private static let finderWait: Duration = .seconds(8)
    private static let finderQuiet: Duration = .seconds(3)
    private static let doubleClickGap: Duration = .milliseconds(100)
    private static let finderPoll: Duration = .milliseconds(50)

    func runFinder(_ verb: String, _ rest: String, verdict: inout EditorVerdict) async throws -> Bool {
        switch verb {
        case "termdoubleclick": try await terminalDoubleClick(rest)
        case "termdrag": try await terminalDrag(rest)
        case "closefinder": try await closeFinder()
        case "expect-selected":
            let selected = terminalAreas().compactMap { $0.string(kAXSelectedTextAttribute) }.filter { !$0.isEmpty }
            let matched = rest.isEmpty ? selected.isEmpty : selected.contains { $0.contains(rest) }
            verdict.expect(matched, "selected in a terminal: \"\(rest)\" (is: \(selected))")
        case "expect-finder":
            let matched = try await expectFinder(rest)
            verdict.expect(matched, "a Finder window \"\(rest)\" (Finder windows: \(finderTitles()))")
        case "expect-no-finder":
            try await Waiter.pause(Self.finderQuiet)
            verdict.expect(finderTitles().isEmpty, "no Finder window (Finder windows: \(finderTitles()))")
        case "expect-finder-item":
            let matched = try await Waiter.until(timeout: Self.finderWait) {
                finderSelection().contains { $0.contains(rest) }
            }
            verdict.expect(matched, "\"\(rest)\" is selected in Finder (selected: \(finderSelection()))")
        default: return false
        }
        return true
    }

    // MARK: Pointer

    private func terminalBounds(of text: String) throws -> CGRect {
        for area in terminalAreas() {
            guard let value = area.valueText, let range = value.range(of: text, options: .backwards) else { continue }
            let location = value.utf16.distance(from: value.utf16.startIndex, to: range.lowerBound)
            if let bounds = Self.bounds(of: area, location: location, length: text.utf16.count) {
                return bounds
            }
        }
        throw EditorCheckError.notFound("a terminal showing \"\(text)\"")
    }

    /// The pointer rests on the point first, so the path under it is checked as under a hand.
    private func hostedHover(_ point: CGPoint) async throws {
        guard InputGate.isHostedRunner, gate.mode == .classic else {
            throw InputGateError.needsIdle("a real pointer on a terminal: hosted only")
        }
        guard InputGate.windowOwner(at: point) == context.pid else {
            throw EditorCheckError.notFound("the copy in front at \(point)")
        }
        try gate.postDragPointer(.mouseMoved, at: point, from: point)
        try await Waiter.pause(Timing.pointerDragHold)
    }

    private func terminalDoubleClick(_ text: String) async throws {
        let bounds = try terminalBounds(of: text)
        let point = CGPoint(x: bounds.midX, y: bounds.midY)
        try await hostedHover(point)
        for count in 1 ... 2 {
            for type in [CGEventType.leftMouseDown, .leftMouseUp] {
                try gate.postDragPointer(type, at: point, from: point, clickCount: count)
                try await Waiter.pause(Timing.dragEventGap)
            }
            try await Waiter.pause(Self.doubleClickGap)
        }
    }

    private func terminalDrag(_ text: String) async throws {
        let bounds = try terminalBounds(of: text)
        let start = CGPoint(x: bounds.minX + 2, y: bounds.midY)
        try await hostedHover(start)
        try await gate.pointerDrag(
            from: start, to: CGPoint(x: bounds.maxX - 2, y: bounds.midY), steps: Limits.pointerDragSteps
        )
    }

    // MARK: Finder

    private func finderWindows() -> [AXElement] {
        guard InputGate.isHostedRunner,
              let finder = NSRunningApplication.runningApplications(withBundleIdentifier: Self.finderID).first
        else { return [] }
        return AXElement.application(pid: finder.processIdentifier).windows
            .filter { $0.subrole == kAXStandardWindowSubrole }
    }

    /// Waits for a Finder window titled `title`, by Accessibility or on screen; logs how long after the step began it
    /// came (the click before it ended about `Timing.dragEventGap` earlier), and every Finder window when none came.
    private func expectFinder(_ title: String) async throws -> Bool {
        let clock = ContinuousClock()
        let start = clock.now
        let matched = try await Waiter.until(timeout: Self.finderWait, poll: Self.finderPoll) {
            finderTitles().contains(title) || finderScreenTitles(onScreen: true).contains(title)
        }
        let interval = String(format: "%.2f", NSEvent.doubleClickInterval)
        if matched {
            let elapsed = (clock.now - start).components
            let milliseconds = elapsed.seconds * 1000 + elapsed.attoseconds / 1_000_000_000_000_000
            context.log("Finder window \"\(title)\" after \(milliseconds) ms (double-click interval \(interval) s)")
        } else {
            context.log("no Finder window \"\(title)\": on screen \(finderScreenTitles(onScreen: true)), "
                + "all spaces \(finderScreenTitles(onScreen: false)), Accessibility \(finderTitles())")
        }
        return matched
    }

    /// The titles of Finder's normal windows in the window server's list: on the screen now, or in every space.
    private func finderScreenTitles(onScreen: Bool) -> [String] {
        let options: CGWindowListOption = onScreen ? [.optionOnScreenOnly, .excludeDesktopElements] : [.optionAll]
        guard let windows = CGWindowListCopyWindowInfo(options, kCGNullWindowID) as? [[String: Any]] else {
            return []
        }
        return windows.compactMap { info in
            guard info[kCGWindowOwnerName as String] as? String == "Finder",
                  info[kCGWindowLayer as String] as? Int == 0
            else { return nil }
            return info[kCGWindowName as String] as? String ?? "?"
        }
    }

    private func finderTitles() -> [String] {
        finderWindows().map { $0.title ?? "" }
    }

    /// The names under every selected element of Finder's windows (a row's cells, an icon).
    private func finderSelection() -> [String] {
        finderWindows().flatMap { window in
            EditorAX.all(under: window) { $0.bool(kAXSelectedAttribute) == true }.flatMap { item in
                EditorAX.all(under: item) { _ in true }
                    .flatMap { EditorAX.names($0) + [$0.valueText].compactMap(\.self) }
                    + EditorAX.names(item)
            }
        }
    }

    private func closeFinder() async throws {
        let finder = NSRunningApplication.runningApplications(withBundleIdentifier: Self.finderID).first
        for window in finderWindows() {
            guard let button = window.element(kAXCloseButtonAttribute), let finder else { continue }
            let error = try gate.pressFinderClose(button, finder: finder.processIdentifier)
            context.log("closed the Finder window \(window.title ?? "?"): \(error.rawValue)")
        }
        _ = try await Waiter.until(timeout: Self.finderWait) { finderWindows().isEmpty }
        try await hostedOpen(context.paths.copyApp)
    }
}
