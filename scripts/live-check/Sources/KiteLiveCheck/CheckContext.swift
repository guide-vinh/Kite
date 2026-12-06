import AppKit
import LiveCheckCore

/// Everything a check may use: the copy's PID and AX application element (read freely), the `InputGate` (the only
/// way to send input), the fixtures, screenshots, sampling, the log, and the relaunch hook (quit, relaunch, open
/// fixtures in the copy). One context per run; after a relaunch `pid` is the new PID everywhere.
@MainActor
final class CheckContext {
    private(set) var pid: pid_t
    let identity: CopyIdentity
    let paths: AgentPaths
    let gate: InputGate
    let tools: ToolBox
    let console: Console
    let evidence: EvidenceStore
    /// The appearance of the current launch (changed by `relaunch(appearance:)`).
    private(set) var appearance: Appearance
    /// The check being run (set by the runner), for screenshot names.
    var currentCheckID = ""
    /// A failing check's screenshot taken before its own cleanup closed its windows (`TerminalDriver.session`); the
    /// runner reports it instead of a shot taken after the check, which would show the Welcome window (AXSLOT N.png).
    /// The runner clears it before each check.
    var failureScreenshot: ScreenshotResult?
    /// A check's own shot of its project window, raised first, taken before its cleanup closed it
    /// (`TerminalDriver.captureProjectWindow`): the runner reports it for a pass too, instead of a shot taken after
    /// the check, which would show the Welcome window (LIVE018). The runner clears it before each check.
    var resultScreenshot: ScreenshotResult?

    init(
        pid: pid_t,
        paths: AgentPaths,
        gate: InputGate,
        tools: ToolBox,
        console: Console,
        evidence: EvidenceStore,
        appearance: Appearance
    ) {
        self.pid = pid
        identity = paths.identity
        self.paths = paths
        self.gate = gate
        self.tools = tools
        self.console = console
        self.evidence = evidence
        self.appearance = appearance
    }

    /// The copy's AX application element (read-only; act through `gate`).
    var app: AXElement {
        .application(pid: pid)
    }

    /// A fixture path, e.g. `fixture("in-sync")` or `fixture("editor-sample/Sample.swift")`.
    func fixture(_ relativePath: String) -> URL {
        paths.fixtures.appendingPathComponent(relativePath)
    }

    /// The copy is still running with its own bundle id.
    var copyIsAlive: Bool {
        guard let app = NSRunningApplication(processIdentifier: pid) else { return false }
        return identity.isCopy(bundleID: app.bundleIdentifier) && !app.isTerminated
    }

    /// Screenshot of the copy's window as the current check's next PNG, only while the copy is frontmost and the
    /// window on screen (`CaptureGuard`; a skip is logged and noted, nothing else is captured).
    /// With `windowTitle`, that window of the copy when its title is readable, else the largest.
    func screenshot(windowTitle: String? = nil) async -> ScreenshotResult {
        let url = evidence.nextScreenshotURL(checkID: currentCheckID)
        var screenshotter = WindowScreenshotter(pid: pid, identity: identity, tools: tools)
        screenshotter.isBackground = gate.mode == .background
        let shot = await screenshotter.capture(to: url, windowTitle: windowTitle)
        if let note = shot.note, note.hasPrefix(CaptureGuard.skippedPrefix) {
            log(note)
        }
        return shot
    }

    /// Memory and CPU of the copy (no focus needed).
    func sample() async throws -> ProcessSample? {
        let result = try await tools.shell.run(tools.tool("ps"), ["-o", "rss=,%cpu=", "-p", String(pid)])
        return result.succeeded ? ProcessSample.parse(result.output) : nil
    }

    func log(_ text: String) {
        console.line("[\(currentCheckID)] \(text)")
    }

    // MARK: Relaunch hook (R, V1.restore, appearance changes)

    private var launcher: CopyLauncher {
        CopyLauncher(
            paths: paths, tools: tools, console: console,
            liveCheckHook: CopyHookPolicy.usesHook(mode: gate.mode, environment: ProcessInfo.processInfo.environment),
            background: gate.mode == .background
        )
    }

    /// Quits the copy normally (`terminate()`, so it saves its state), waits, and force-quits only if it does not
    /// exit (said in the log). Preferences and saved state are kept. Throws `HarnessError.quitFailed` (aborts the run).
    func quitCopy() async throws {
        let terminator = CopyTerminator(identity: identity, console: console, label: "[\(currentCheckID)] quit")
        // Focus-safe mode: a normal quit only while the copy is frontmost (its quit question would activate it).
        let quit = gate.mode == .focusSafe ? terminator.quitForCleanup : terminator.quit
        gate.stealWatch?.noteStep("quit")
        guard try await quit(pid) else {
            throw HarnessError.quitFailed("pid \(pid) is still running")
        }
        // try?: the PID file may already be gone; the next launch writes a new one.
        try? FileManager.default.removeItem(at: paths.pidFile)
    }

    /// Launches the same prepared copy by path again (quitting it first if it still runs), optionally with another
    /// appearance, extra arguments, and fixture URLs to open (like `open -a <copy> <folder>`). Then the new PID is
    /// used everywhere: this context, the `InputGate`, the PID file, the conflict check and screenshots. The copy is
    /// activated by this launch (part of the check that asks for it) unless `activates` is false (the runner's fresh
    /// relaunch when no re-activation is left); the guard still checks before every event. The UI is English unless
    /// `language` asks otherwise for this launch only (a later relaunch without it is English again). `acceptsTerms`
    /// false leaves the Terms pre-acceptance out of this launch (LF.terms).
    func relaunch(
        appearance: Appearance? = nil,
        extraArguments: [String] = [],
        opening urls: [URL] = [],
        activates: Bool = true,
        language: UILanguage = .english,
        acceptsTerms: Bool = true,
        environment: [String: String] = [:]
    ) async throws {
        if copyIsAlive {
            log("relaunch: the copy is still running; quitting it first")
            try await quitCopy()
        }
        let chosen = appearance ?? self.appearance
        var options = LaunchOptions(appearance: chosen, extraArguments: extraArguments, urls: urls)
        options.activates = activates && gate.mode.activatesCopy
        options.language = language
        options.acceptsTerms = acceptsTerms
        options.environment = environment
        let newPID = try await launcher.launch(options)
        log("relaunched: pid \(pid) → \(newPID) (\(chosen.rawValue), \(language.rawValue))")
        pid = newPID
        self.appearance = chosen
        gate.retarget(pid: newPID)
    }

    /// AR.sparkle: the copy was launched again by someone else (Sparkle's installer); `newPID` is used everywhere from
    /// now on, as after `relaunch`. That launch has no harness arguments: no hook, so only reading works until the next
    /// `relaunch`.
    func adopt(pid newPID: pid_t) throws {
        try Data("\(newPID)\n".utf8).write(to: paths.pidFile, options: .atomic)
        log("adopted: pid \(pid) → \(newPID)")
        pid = newPID
        gate.retarget(pid: newPID)
    }

    /// While the copy runs: opens fixture URLs with it (no new instance, no activation).
    func openWithCopy(_ urls: [URL]) async throws {
        guard copyIsAlive else { throw HarnessError.copyDied }
        try await launcher.open(urls, inRunning: pid)
    }
}
