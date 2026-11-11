import AppKit
import LiveCheckCore

/// Everything a check may use: the copy's PID and AX application element (read freely), the `InputGate` (the only
/// way to send input), the fixtures, screenshots, sampling, and the log. One context per run.
@MainActor
final class CheckContext {
    let pid: pid_t
    let identity: CopyIdentity
    let paths: AgentPaths
    let gate: InputGate
    let tools: ToolBox
    let console: Console
    let evidence: EvidenceStore
    let appearance: Appearance
    /// The check being run (set by the runner), for screenshot names.
    var currentCheckID = ""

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

    /// Screenshot of the copy's window (no focus needed) as the current check's next PNG.
    func screenshot(windowTitle: String? = nil) async -> ScreenshotResult {
        let url = evidence.nextScreenshotURL(checkID: currentCheckID)
        return await WindowScreenshotter(pid: pid, tools: tools).capture(to: url, windowTitle: windowTitle)
    }

    /// Memory and CPU of the copy (no focus needed).
    func sample() async throws -> ProcessSample? {
        let result = try await tools.shell.run(tools.tool("ps"), ["-o", "rss=,%cpu=", "-p", String(pid)])
        return result.succeeded ? ProcessSample.parse(result.output) : nil
    }

    func log(_ text: String) {
        console.line("[\(currentCheckID)] \(text)")
    }
}
