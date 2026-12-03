import ApplicationServices
import CoreGraphics
import Foundation
import LiveCheckCore

/// Driving the copy for the terminal, window and project checks, built on Peer 3's `V1Workspace` (project window,
/// rail tiles, Kite terminal text, typing, ⌃C, Terminate answers, closing projects, the engine setting). What this
/// adds: projects anywhere under the fixtures (`in-sync`, `ahead`, `third`, `open-later/one`), a "shows" test that
/// also accepts "<file> — <project>" titles, terminal pills as elements, new tabs by "+", and reading the copy's
/// own settings domain. Every event goes through `InputGate`.
@MainActor
struct TerminalDriver {
    let context: CheckContext
    let workspace: V1Workspace

    init(context: CheckContext) {
        self.context = context
        workspace = V1Workspace(context: context)
    }

    var app: AXElement {
        context.app
    }

    /// The front project window, or a "not found" error.
    func window() throws -> AXElement {
        guard let window = workspace.frontWindow else { throw V1CheckError.notFound("a project window") }
        return window
    }

    /// The front window shows `name`: title `name` or "<file> — name", and its tile says "current project".
    func shows(_ name: String) -> Bool {
        guard let window = workspace.frontWindow,
              ProjectWindowTitle.shows(window.title, project: name) else { return false }
        return workspace.tileState(name, in: window)?.isCurrent == true
    }

    func waitUntilShown(_ name: String, what: String) async throws {
        guard try await Waiter.until(timeout: Timing.projectOpenTimeout, { shows(name) }) else {
            throw workspace.notShown(name, what)
        }
    }

    /// Opens `fixtures/<relative>` with the running copy (as `open -a <copy> <folder>` does) and waits for it.
    func open(_ relative: String) async throws {
        try await context.openWithCopy([context.fixture(relative)])
        try await waitUntilShown(Self.name(of: relative), what: "after opening it by path")
    }

    /// Like `V1Workspace.openKiteProjects`, for any fixture folders: the Kite engine (AX-readable terminal text) for
    /// new tabs, the first folder opened (relaunching once when the running copy did not pick the engine up), then
    /// the others. Afterwards the last folder is shown.
    func openKite(_ relatives: [String]) async throws {
        guard let first = relatives.first else { return }
        try await workspace.useKiteEngine()
        try await open(first)
        if try await !workspace.waitForTerminal() {
            context.log("no Kite terminal text area: relaunching once so new tabs read \(V1Labels.engineKey)")
            try await workspace.quitCleanly()
            try await context.relaunch()
            try await waitUntilShown(Self.name(of: first), what: "after the relaunch")
            guard try await workspace.waitForTerminal() else {
                throw V1CheckError.notFound("a Kite terminal text area in \(first) after the relaunch")
            }
        }
        for relative in relatives.dropFirst() {
            try await open(relative)
        }
        guard try await workspace.waitForTerminal() else { throw V1CheckError.notFound("a Kite terminal text area") }
    }

    /// Shows `name` by pressing its rail tile (AXPress), and waits for it.
    func select(_ name: String) async throws {
        if shows(name) {
            return
        }
        guard let tile = try workspace.tile(name, in: window())
        else { throw V1CheckError.notFound("rail tile \(name); saw \(workspace.shownReadout())") }
        try context.gate.press(tile)
        guard try await Waiter.until(timeout: Timing.switchTimeout, { shows(name) }) else {
            throw workspace.notShown(name, "after pressing its tile")
        }
    }

    /// The shown project's terminal pills in strip order (buttons with the "Close Tab" action outside the editor's
    /// tab bar, as `V1Workspace.terminalTabCount` counts them).
    func pills(in window: AXElement) -> [AXElement] {
        let editorTabs = AXSearch.first(AXQuery(label: V1Labels.editorTabs), under: window)
        let editorOwned = editorTabs.map { AXSearch.all(AXQuery(), under: $0).map(\.raw) } ?? []
        let pills = AXSearch.all(AXQuery(role: kAXButtonRole), under: window).filter { element in
            element.actionNames.contains { V1ActionName.matches($0, V1Labels.closeTabAction) }
                && !editorOwned.contains { CFEqual($0, element.raw) }
        }
        return pills.sorted { (TerminalAX.frame(of: $0)?.minX ?? 0) < (TerminalAX.frame(of: $1)?.minX ?? 0) }
    }

    /// Presses the header's "+" and waits for one more pill. Returns the new count.
    @discardableResult
    func newTab() async throws -> Int {
        let window = try window()
        let before = pills(in: window).count
        guard let plus = TerminalAX.button(TerminalLabels.newTabButton, under: window) else {
            throw V1CheckError.notFound("the terminal header's \"\(TerminalLabels.newTabButton)\" button")
        }
        try context.gate.press(plus)
        guard try await Waiter.until(timeout: Timing.terminalUIWait, { pills(in: window).count > before }) else {
            throw V1CheckError.timedOut("a new terminal pill after pressing \"+\"")
        }
        return pills(in: window).count
    }

    /// Runs a check's steps, then always `cleanup` (which logs its own errors) and `finish()`, also when a step
    /// throws (the error is then rethrown for the runner). Returns the verdict's outcome. When a step throws or the
    /// verdict failed, the front project window is captured first, while it still shows the failure
    /// (`CheckContext.failureScreenshot`).
    func session(
        cleanup: () async -> Void = {},
        _ steps: (inout TerminalVerdict) async throws -> Void
    ) async throws -> CheckOutcome {
        var verdict = TerminalVerdict()
        do {
            try await steps(&verdict)
        } catch {
            await captureFailure()
            await cleanup()
            await finish()
            throw error
        }
        if verdict.hasFailed {
            await captureFailure()
        }
        await cleanup()
        await finish()
        return verdict.outcome
    }

    /// Screenshot of the front project window (by its title; the largest window when titles are not readable).
    private func captureFailure() async {
        let title = workspace.frontWindow?.title
        let shot = await context.screenshot(windowTitle: title)
        context.failureScreenshot = shot
        context.log("failure screenshot of \(title.map { "\"\($0)\"" } ?? "the largest window"): "
            + (shot.url?.lastPathComponent ?? shot.note ?? "none"))
    }

    /// The check's result shot (`CheckContext.resultScreenshot`): the copy's front project window is raised (AXRaise on
    /// the copy's own window, through the input gate) and captured by its title, before the cleanup closes it.
    func captureProjectWindow() async {
        let window = workspace.frontWindow
        if let window {
            do {
                try context.gate.perform(kAXRaiseAction, on: window)
            } catch {
                context.log("raise the project window: \(error.localizedDescription)")
            }
        }
        let title = window?.title
        let shot = await context.screenshot(windowTitle: title)
        context.resultScreenshot = shot
        context.log("result screenshot of \(title.map { "\"\($0)\"" } ?? "the largest window"): "
            + (shot.url?.lastPathComponent ?? shot.note ?? "none"))
    }

    /// Runs `body`, logging (not throwing) its error: for cleanup steps.
    func logging(_ what: String, _ body: () async throws -> Void) async {
        do {
            try await body()
        } catch {
            context.log("cleanup \(what): \(error.localizedDescription)")
        }
    }

    /// Ends a session: closes every project (answering Terminate, which also ends running commands) and puts the
    /// engine setting back. Errors are logged, so the check's own outcome stays.
    func finish() async {
        do {
            try await workspace.closeAllProjects()
            try await workspace.clearEngineSetting()
        } catch {
            context.log("session end: \(error.localizedDescription) (the copy may not be in its start state)")
        }
    }

    /// The copy's settings (`defaults export <copy domain> -`, read-only).
    func prefs() async throws -> TerminalPrefs {
        let domain = context.identity.bundleID
        try CleanupPathPolicy(identity: context.identity).validate(domain)
        let result = try await context.tools.shell.run(context.tools.tool("defaults"), ["export", domain, "-"])
        return TerminalPrefs(exported: Data(result.output.utf8))
    }

    /// Waits until the copy's settings satisfy `test`; returns the last reading.
    func waitForPrefs(_ test: (TerminalPrefs) -> Bool) async throws -> TerminalPrefs {
        var last = try await prefs()
        _ = try await Waiter.until(timeout: Timing.prefsWait) {
            last = try await prefs()
            return test(last)
        }
        return last
    }

    /// The last path component of a fixture folder (its rail and window name).
    static func name(of relative: String) -> String {
        URL(fileURLWithPath: relative).lastPathComponent
    }
}
