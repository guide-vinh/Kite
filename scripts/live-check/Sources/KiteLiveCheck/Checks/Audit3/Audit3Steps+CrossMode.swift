import ApplicationServices
import CoreGraphics
import Foundation
import LiveCheckCore

/// CROSSMODE (2026-12-05 audit): the steps that walk one feature under another mode — the terminal's own text, a
/// click on text printed in a terminal (a link) with the real pointer, full screen, and the update relaunch.
///
///     termtext <label> | expect-term <text> | expect-no-term <text> (a text wrapped at the terminal's width counts
///     as shown, for both: `TerminalWrapReading`)
///     expect-claude <name> (a terminal shows Kite's launch line of the Claude session <name>, `--settings` and the
///     wrapped rows allowed: `ClaudeLaunchReading`) | expect-key-window <title> (the copy's focused window is titled
///     <title>, or "<tab> — <title>")
///     termclick <text> | termcmdclick <text>   (real pointer in classic mode; the copy's hook click in background)
///     fullscreen on|off | updaterelaunch | startstub <name> <session id>
///     focusterm [last] (real click inside the focused window's first, or last shown, terminal) | realkey <key> (a real
///     HID key stroke) expect-strip <pane> <count> (the focused (else first) window's <pane>th editor tab strip, 1 =
///     left, holds <count> tabs) expect-tab <text> (a tab of the focused window's editor strips has a label containing
///     <text>) closeviewer (Esc only while an image viewer shows; with none shown the Esc would reach the shell, whose
///     line editor then eats the next key: the TABSFIX finding behind CROSSMODE F15)
extension Audit3Steps {
    /// The verbs of this extension; `false` when `verb` is not one of them.
    func runCrossMode(_ verb: String, _ rest: String, verdict: inout EditorVerdict) async throws -> Bool {
        switch verb {
        case "termtext": termText(rest)
        case "termclick": try await terminalClick(rest, flags: [])
        case "termcmdclick": try await terminalClick(rest, flags: .maskCommand)
        case "fullscreen": try await fullScreen(rest != "off")
        case "updaterelaunch": try await updateRelaunch()
        case "startstub": try await startStub(rest)
        case "focusterm": try await focusTerminal(last: rest == "last")
        case "closeviewer": try await closeViewer()
        case "realkey":
            guard let stroke = Audit3KeySpec.parse(rest) else { throw EditorCheckError.notFound("key \(rest)") }
            try await gate.sendReal(stroke, what: rest)
        default:
            if try expectCrossMode(verb, rest, verdict: &verdict) {
                return true
            }
            return try await runState(verb, rest, verdict: &verdict)
        }
        return true
    }

    /// The `expect-…` verbs of this extension; `false` when `verb` is not one of them.
    func expectCrossMode(_ verb: String, _ rest: String, verdict: inout EditorVerdict) throws -> Bool {
        switch verb {
        case "expect-term":
            let shown = terminalTexts().contains { TerminalWrapReading.shows(rest, in: $0) }
            verdict.expect(shown, "a terminal shows \"\(rest)\"")
        case "expect-no-term":
            let shown = terminalTexts().contains { TerminalWrapReading.shows(rest, in: $0) }
            verdict.expect(!shown, "no terminal shows \"\(rest)\"")
        case "expect-claude":
            verdict.expect(
                terminalTexts().contains { ClaudeLaunchReading.showsLaunch(of: rest, in: $0) },
                "a terminal shows Kite's launch line `claude … --name \(rest)`"
            )
        case "expect-key-window":
            let title = focusedWindow?.title ?? "none"
            let isRight = title == rest || title.hasSuffix(Self.titleSeparator + rest) // "cm" is not "x — cm2".
            verdict.expect(isRight, "the focused window is \"\(rest)\" or \"… — \(rest)\" (is: \(title))")
        case "expect-tab":
            let labels = stripTabs().joined().compactMap(\.label)
            verdict.expect(labels.contains { $0.contains(rest) }, "an editor tab \"\(rest)\" (tabs: \(labels))")
        case "expect-strip":
            let parts = rest.split(separator: " ").compactMap { Int($0) }
            guard parts.count == 2 else { throw EditorCheckError.notFound("expect-strip needs `<pane> <count>`") }
            let counts = stripTabs().map(\.count)
            verdict.expect(
                counts.count >= parts[0] && counts[parts[0] - 1] == parts[1],
                "editor strip \(parts[0]) holds \(parts[1]) tabs (strips: \(counts))"
            )
        default: return false
        }
        return true
    }

    // MARK: Terminal text

    /// Every terminal text area of the copy (role AXTextArea, label "Terminal" in English and Vietnamese), focused
    /// window first.
    func terminalAreas() -> [AXElement] {
        orderedWindows.flatMap { window in
            AXSearch.all(AXQuery(role: kAXTextAreaRole), under: window)
                .filter { Self.terminalLabels.contains($0.label ?? "") }
        }
    }

    /// Between the active tab and the project in a project window's title ("app.swift — cm").
    static let titleSeparator = " — "

    static let terminalLabels: Set<String> = ["Terminal", "Cửa sổ dòng lệnh"]

    func terminalTexts() -> [String] {
        terminalAreas().compactMap(\.valueText)
    }

    func termText(_ label: String) {
        var lines = ["# terminal texts: \(label)"]
        for (index, area) in terminalAreas().enumerated() {
            let frame = EditorAX.frame(area)
                .map { "\(Int($0.minX)),\(Int($0.minY)) \(Int($0.width))x\(Int($0.height))" }
            lines.append("## terminal \(index + 1) at \(frame ?? "?")")
            lines += (area.valueText ?? "").split(separator: "\n", omittingEmptySubsequences: false).map(String.init)
        }
        readoutLines(lines)
    }

    /// Esc to the image viewer, sent only while one shows (its Close Image Viewer button is in a window of the copy).
    func closeViewer() async throws {
        let shown = orderedWindows.contains { window in
            EditorAX.first(under: window) { EditorAX.names($0).contains(Self.closeViewerLabel) } != nil
        }
        guard shown else {
            context.log("closeviewer: no image viewer shows; no Esc sent")
            return
        }
        try await key("esc", times: 1)
        context.log("closeviewer: Esc sent to the image viewer")
    }

    static let closeViewerLabel = "Close Image Viewer"

    /// The tabs of each "Editor tabs" strip (in English or Vietnamese) of the focused (else first) window, left pane
    /// first: the buttons in the strip's scroll area (the strip's own buttons, New Tab and the like, sit outside it).
    func stripTabs() -> [[AXElement]] {
        guard let window = focusedWindow ?? context.app.windows.first else { return [] }
        let strips = EditorAX.all(under: window) { element in
            element.role == kAXGroupRole && element.label.map(V1Labels.editorTabsAnyLanguage.contains) == true
        }
        return strips.map { strip in
            let areas = strip.children.filter { $0.role == EditorAX.scrollAreaRole }
            return areas.flatMap { EditorAX.all(under: $0) { $0.role == kAXButtonRole } }
        }
    }

    /// The editors ("Editor" text areas) of every window, in window order (`ed:` targets, BASICS2; TREEDROP).
    func editorAreas() -> [AXElement] {
        orderedWindows.flatMap { window in
            AXSearch.all(AXQuery(role: kAXTextAreaRole), under: window).filter { $0.label == "Editor" }
        }
    }

    // MARK: Pointer

    /// A click on the middle of the last occurrence of `text` in the first terminal that shows it (the terminal's
    /// `AXBoundsForRange`), with `flags` held (⌘ for a link): the real pointer in classic mode, the copy's hook click
    /// in background mode. The point and the terminal go to the log.
    func terminalClick(_ text: String, flags: CGEventFlags) async throws {
        for area in terminalAreas() {
            guard let value = area.valueText, let range = value.range(of: text, options: .backwards) else { continue }
            let location = value.utf16.distance(from: value.utf16.startIndex, to: range.lowerBound)
            let length = text.utf16.count
            guard let bounds = Self.bounds(of: area, location: location, length: length) else {
                throw EditorCheckError.notFound("AXBoundsForRange of \"\(text)\" in a terminal")
            }
            let point = CGPoint(x: bounds.midX, y: bounds.midY)
            context
                .log(
                    "terminal click on \"\(text)\" at \(Int(point.x)),\(Int(point.y)) (bounds \(bounds)), flags \(flags.rawValue)"
                )
            let modifiers: KeyModifiers = flags.isEmpty ? [] : [.command]
            if gate.mode == .background {
                try await gate.clickThroughHook(at: point, modifiers: modifiers) // mouseDown on the view at the point.
            } else {
                // The real pointer, ⌘ released after it (`pointerClick`). A ⌘-click posted to the copy's PID never
                // opened a file link (hosted runs 47503323021 to 47519442830, Split, Tabs and the right pane alike):
                // AppKit takes a PID-posted click where the HID cursor is, not at the event's point (IDLEWIN).
                // It moves onto the text first: a folder path opens only once the hover check found it (F1HARNESS).
                try await gate.pointerClick(at: point, modifiers: modifiers, approach: true)
            }
            return
        }
        throw EditorCheckError.notFound("a terminal showing \"\(text)\"")
    }

    /// A real-pointer click near the bottom left of the focused window's first terminal (its prompt line area), so
    /// typing goes to that terminal and not to an editor a link click opened.
    func focusTerminal(last: Bool = false) async throws {
        let areas = terminalAreas()
        guard let area = last ? areas.last : areas.first, let frame = EditorAX.frame(area) else {
            throw EditorCheckError.notFound("a terminal in the copy's windows")
        }
        try await gate.pointerClick(at: CGPoint(x: frame.minX + frame.width * 0.75, y: frame.maxY - 8))
        context
            .log(
                "focus click in the terminal at \(Int(frame.minX)),\(Int(frame.minY)) \(Int(frame.width))x\(Int(frame.height))"
            )
    }

    static func bounds(of area: AXElement, location: Int, length: Int) -> CGRect? {
        var range = CFRange(location: location, length: length)
        guard let parameter = AXValueCreate(.cfRange, &range) else { return nil }
        var value: CFTypeRef?
        let error = AXUIElementCopyParameterizedAttributeValue(
            area.raw, kAXBoundsForRangeParameterizedAttribute as CFString, parameter, &value
        )
        guard error == .success, let value, CFGetTypeID(value) == AXValueGetTypeID() else { return nil }
        var rect = CGRect.zero
        guard AXValueGetValue(unsafeDowncast(value, to: AXValue.self), .cgRect, &rect) else { return nil }
        return rect
    }

    /// `startstub <name> <session id>`: the claude stub `name` in the shown tab, with a Claude pid file naming the
    /// session id (as AR.relaunch does), so an update relaunch resumes it with `claude --resume <id>`.
    func startStub(_ rest: String) async throws {
        let parts = rest.split(separator: " ").map(String.init)
        guard parts.count == 2 else { throw EditorCheckError.notFound("startstub needs `<name> <session id>`") }
        let driver = UpdateRelaunchDriver(context: context)
        let folder = context.paths.fixtures.appending(path: "cm")
        try await driver.startStub(parts[0], sessionID: parts[1], cwd: folder)
    }

    // MARK: Window and relaunch

    /// The focused (else first) window in or out of full screen: ⌃⌘F, else `AXFullScreen` (`TerminalDriver`).
    func fullScreen(_ on: Bool) async throws {
        guard let window = focusedWindow ?? context.app.windows.first else {
            throw EditorCheckError.notFound("a window of the copy")
        }
        let route = try await TerminalDriver(context: context).toggleFullScreen(window, to: on)
        context.log("full screen \(on ? "on" : "off") by \(route)")
    }

    /// The update relaunch as AR.relaunch does it: the copy's `updateRelaunch` hook command (background mode), the
    /// quit question answered, the build bumped as an installed update bumps it, and the copy launched again with the
    /// fixture shell. The marker and the copy's answer go to the log. The copy is deleted at the end of the run, so
    /// the bumped build does not outlive it.
    func updateRelaunch() async throws {
        let driver = UpdateRelaunchDriver(context: context)
        let reply = try await driver.sendUpdateRelaunch()
        context.log("update relaunch: \(reply.detail)")
        _ = try await Waiter.until(timeout: Timing.updateRelaunchMarkerWait) {
            try await (driver.pref(UpdateRelaunchLabels.markerKey) ?? "").contains("tabIndex")
        }
        try await context.log("relaunch marker: \(driver.pref(UpdateRelaunchLabels.markerKey) ?? "none")")
        guard try await driver.waitForQuit(timeout: Timing.updateRelaunchQuitWait) else {
            throw EditorCheckError.timedOut("the copy quitting for the update relaunch")
        }
        let build = try await driver.build()
        guard let next = UpdateRelaunchFixture.nextBuild(after: build) else {
            throw EditorCheckError.notFound("a numeric CFBundleVersion in the copy (\(build))")
        }
        try await driver.setBuild(next)
        try await context.relaunch(environment: driver.fixture.launchEnvironment)
        try await Waiter.pause(.seconds(3))
        context.log("update relaunch done: build \(build) → \(next)")
    }
}
