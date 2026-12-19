import AppKit
import ApplicationServices
import Foundation
import LiveCheckCore

/// DOCKREOPEN: the steps that leave the copy and come back to it by its Dock icon. GitHub-hosted runner only.
///
///     windowbutton close|minimize <title> (a real click on that button of the window so titled)
///     otherapp (Finder comes to the front) | dockclick (a real click on the copy's Dock icon) | openapp (the running
///     copy opened as `open -a` does, through Launch Services) | opencopy <path> (a fixture item opened with the copy,
///     as a Dock drop does) closekeys (⌘W until no window is left) | clickpanel [<button>] (the menu bar item, then
///     that button of its panel) dropdock <path> (a file or folder of the fixtures dragged onto the copy's Dock icon)
///     expect-front | expect-not-front (the copy is, is not the frontmost app)
///     expect-shown <title> | expect-not-shown <title> (a window so titled is on screen: the window server's list)
///     expect-shown-count <n> (titled windows of the copy on screen) | expect-minimized <title>
///     termsrelaunch (a relaunch without the terms accepted)
/// `<title>`: a project's name, or `(welcome)`. Every expectation waits `dockWait` for the state, after `dockSettle`.
extension Audit3Steps {
    private static let dockWait: Duration = .seconds(4)
    /// Past the Dock's minimise and restore animation, so a state on its way out is not read as the result.
    private static let dockSettle: Duration = .milliseconds(2500)
    /// A terminal tab, its window and Welcome, and one to spare.
    private static let mostCloseKeys = 4
    private static let welcome = "(welcome)"
    static let finderID = "com.apple.finder"
    private static let dragPanelOrigin = CGPoint(x: 60, y: 120)
    private static let dragPanelMiddle = CGPoint(x: 90, y: 150)

    func runDock(_ verb: String, _ rest: String, verdict: inout EditorVerdict) async throws -> Bool {
        switch verb {
        case "windowbutton": try await windowButton(rest)
        case "otherapp": try await hostedOpen(NSWorkspace.shared.urlForApplication(withBundleIdentifier: Self.finderID))
        case "openapp": try await hostedOpen(context.paths.copyApp)
        case "opencopy": try await openWithCopy(rest)
        case "dockclick":
            logDockState("before")
            try await gate.hostedClick(at: dockIconCentre())
            try await Waiter.pause(Self.dockSettle)
            logDockState("after")
        case "closekeys": try await closeAllByKey()
        case "clickpanel": try await clickPanel(rest)
        case "dropdock": try await dropOnDock(rest)
        case "termsrelaunch":
            try await context.relaunch(acceptsTerms: false)
            try await Waiter.pause(Self.dockSettle)
        default: return try await runDockExpectation(verb, rest, verdict: &verdict)
        }
        return true
    }

    private func runDockExpectation(
        _ verb: String, _ rest: String, verdict: inout EditorVerdict
    ) async throws -> Bool {
        switch verb {
        case "expect-front", "expect-not-front":
            let wanted = verb == "expect-front"
            let copy = context.identity.bundleID
            let matched = try await Waiter.until(timeout: Self.dockWait) { (gate.frontmostBundleID == copy) == wanted }
            verdict.expect(
                matched,
                "the copy is \(wanted ? "" : "not ")in front (is: \(gate.frontmostBundleID ?? "?"))"
            )
        case "expect-shown", "expect-not-shown":
            let wanted = verb == "expect-shown"
            let matched = try await Waiter.until(timeout: Self.dockWait) {
                shownTitles().contains { matches($0, rest) } == wanted
            }
            verdict.expect(matched, "\(rest) is \(wanted ? "" : "not ")on screen (on screen: \(shownTitles()))")
        case "expect-shown-count":
            let matched = try await Waiter.until(timeout: Self.dockWait) { shownTitles().count == Int(rest) }
            verdict.expect(matched, "\(rest) window(s) on screen (on screen: \(shownTitles()))")
        case "expect-minimized":
            let matched = try await Waiter
                .until(timeout: Self.dockWait) { minimizedTitles().contains { matches($0, rest) } }
            verdict.expect(matched, "\(rest) is minimised (minimised: \(minimizedTitles()))")
        default: return try await runFinder(verb, rest, verdict: &verdict)
        }
        return true
    }

    // MARK: Windows

    private func matches(_ title: String, _ name: String) -> Bool {
        let wanted = name == Self.welcome ? context.identity.displayName : name
        return title == wanted || title.hasSuffix(" — " + wanted)
    }

    private func shownTitles() -> [String] {
        WindowLocator.windows(pid: context.pid).compactMap(\.title).filter { !$0.isEmpty }
    }

    private func minimizedTitles() -> [String] {
        context.app.windows.filter { $0.bool(kAXMinimizedAttribute) == true }.map { $0.title ?? "" }
    }

    private func logDockState(_ when: String) {
        context.log("dock \(when): front \(gate.frontmostBundleID ?? "?"), on screen \(shownTitles()), "
            + "minimised \(minimizedTitles()), hidden \(context.app.bool(kAXHiddenAttribute).map(String.init) ?? "?"), "
            + "held flags 0x\(String(CGEventSource.flagsState(.hidSystemState).rawValue, radix: 16))")
    }

    private func windowButton(_ rest: String) async throws {
        let (button, title) = Self.split(rest)
        let attribute = button == "close" ? kAXCloseButtonAttribute : kAXMinimizeButtonAttribute
        guard let window = context.app.windows.first(where: { matches($0.title ?? "", title) }),
              let frame = window.element(attribute).flatMap(EditorAX.frame)
        else { throw EditorCheckError.notFound("the \(button) button of \(title)") }
        let point = CGPoint(x: frame.midX, y: frame.midY)
        guard InputGate.windowOwner(at: point) == context.pid else {
            throw EditorCheckError.notFound("\(title) in front at its \(button) button")
        }
        try await gate.hostedClick(at: point)
        try await Waiter.pause(Self.dockSettle)
        logDockState("\(button) \(title)")
    }

    /// ⌘W until no titled window of the copy is on screen, as a person closes everything by keyboard. Never sent with
    /// no window left: the focus guard would stop the run.
    private func closeAllByKey() async throws {
        for _ in 0 ..< Self.mostCloseKeys where !shownTitles().isEmpty {
            try await key("cmd+w", times: 1)
            try await Waiter.pause(Self.dockSettle)
            logDockState("⌘W")
        }
    }

    /// The menu bar item, then `name` in its panel, also while the copy has no window.
    private func clickPanel(_ name: String) async throws {
        guard let item = attention.menuBar.statusItem.flatMap(EditorAX.frame) else {
            throw EditorCheckError.notFound("the copy's status item")
        }
        try await gate.hostedClick(at: CGPoint(x: item.midX, y: item.midY))
        guard try await Waiter.until(timeout: Self.dockWait, { attention.menuBar.panel != nil }) else {
            throw EditorCheckError.timedOut("the menu bar panel")
        }
        logDockState("panel open")
        guard !name.isEmpty else { return }
        try await Waiter.pause(Self.dockSettle)
        guard let panel = attention.menuBar.panel,
              let frame = EditorAX.first(under: panel, { EditorAX.names($0).contains(name) }).flatMap(EditorAX.frame)
        else { throw EditorCheckError.notFound("\(name) in the menu bar panel") }
        try await gate.hostedClick(at: CGPoint(x: frame.midX, y: frame.midY))
        try await Waiter.pause(Self.dockSettle)
        logDockState("clicked \(name)")
    }

    // MARK: The Dock

    func hostedOpen(_ app: URL?) async throws {
        guard InputGate.isHostedRunner, gate.mode == .classic else {
            throw InputGateError.needsIdle("opening an app: hosted only")
        }
        guard let app else { throw EditorCheckError.notFound("the app to open") }
        _ = try await NSWorkspace.shared.openApplication(at: app, configuration: NSWorkspace.OpenConfiguration())
        try await Waiter.pause(Self.dockSettle)
        logDockState("opened \(app.lastPathComponent)")
    }

    /// `opencopy <path>`: the fixture item opened with the copy through Launch Services, the open-documents event a
    /// drop on the Dock icon sends. The hosted runner's Dock takes no synthetic drop, not even TextEdit's (BASICS3).
    private func openWithCopy(_ path: String) async throws {
        guard InputGate.isHostedRunner, gate.mode == .classic else {
            throw InputGateError.needsIdle("opencopy: hosted only")
        }
        let item = context.fixture(path)
        guard context.paths.isInsideAgentFolder(item) else {
            throw HarnessError.safetyRefusal("opencopy: \(item.path) is outside the agent folder")
        }
        _ = try await NSWorkspace.shared.open(
            [item], withApplicationAt: context.paths.copyApp, configuration: NSWorkspace.OpenConfiguration()
        )
        try await Waiter.pause(Self.dockSettle)
        logDockState("opened \(path) with the copy")
    }

    private func dockIconCentre() throws -> CGPoint {
        guard let frame = attention.dockItem().flatMap(EditorAX.frame), frame.width > 0 else {
            throw EditorCheckError.notFound("the copy's Dock icon")
        }
        return CGPoint(x: frame.midX, y: frame.midY)
    }

    private func dropOnDock(_ path: String) async throws {
        guard InputGate.isHostedRunner, gate.mode == .classic else {
            throw InputGateError.needsIdle("dropdock: a real-pointer drag; hosted only")
        }
        let item = context.fixture(path)
        guard context.paths.isInsideAgentFolder(item) else {
            throw HarnessError.safetyRefusal("dropdock: \(item.path) is outside the agent folder")
        }
        let source = try startSource(at: Self.dragPanelOrigin, files: [item])
        defer { source.process.terminate() }
        let isUp = try await Waiter.until(timeout: Timing.dragSourceStart) {
            WindowLocator.hasWindow(pid: source.process.processIdentifier, over: Self.dragPanelMiddle)
        }
        guard isUp else { throw EditorCheckError.timedOut("the drag source's panel") }
        try await Waiter.pause(Timing.pointerDragHold)
        try await gate.pointerDrag(
            from: Self.dragPanelMiddle, to: dockIconCentre(), steps: Limits.pointerDragSteps, hold: Self.dockSettle
        )
        try await Waiter.pause(Self.dockSettle)
        context.log("drag source: \(source.output.split(separator: "\n").joined(separator: ", "))")
        logDockState("drop \(path)")
    }
}
