import AppKit
import LiveCheckCore

/// Launches the copy by its path with NSWorkspace (`createsNewApplicationInstance`), never by name, records its PID
/// in the PID file, and verifies the PID with `ProcessConflictCheck`. Before every launch, Sparkle is turned off in the
/// copy's preferences domain and read back (`CopyUpdaterSeeder`, brief LC2-p5). After every launch the copy is asked for its full
/// Accessibility tree and the answer logged (`AccessibilityEnhancer`, LC8). Opens fixture URLs in the running copy.
/// Every call first reads the copy's Info.plist back (only the prepared copy) and refuses any URL that is not a
/// fixture. Every launch runs the copy with the fixture shell and first proves that its shells resolve `claude` and
/// `codex` to the stubs (`CopyShellProbe`, AUDIT3 run 7).
@MainActor
struct CopyLauncher {
    let paths: AgentPaths
    let tools: ToolBox
    let console: Console
    /// Background mode (LIVEFREE): every launch adds `CopyHook.launchArgument`, so the copy's Debug build opens its
    /// command channel.
    var liveCheckHook = false
    /// Background mode: the copy never activates itself (`CopyHook.backgroundArgument`).
    var background = false

    func launch(appearance: Appearance, extraArguments: [String] = []) async throws -> pid_t {
        try await launch(LaunchOptions(appearance: appearance, extraArguments: extraArguments))
    }

    func launch(_ options: LaunchOptions) async throws -> pid_t {
        try requirePreparedCopy()
        try requireFixtures(options.urls)
        let seeder = CopyUpdaterSeeder(paths: paths, tools: tools, console: console)
        try await seeder.seed()
        try await seeder.requireOff()
        try await CopyAppearanceSeeder(paths: paths, tools: tools, console: console).force(options.appearance)
        let environment = try await shellEnvironment(extra: options.environment)
        let configuration = NSWorkspace.OpenConfiguration()
        configuration.createsNewApplicationInstance = true
        configuration.activates = options.activates
        configuration.hides = options.hides
        configuration.addsToRecentItems = false
        configuration.environment = environment
        let screen = try ScreenReader.copyArguments()
        console.line(screen.note)
        configuration.arguments = LaunchArguments.build(
            appearance: options.appearance, language: options.language, acceptsTerms: options.acceptsTerms,
            extra: options.extraArguments + CopyHook.copyArguments(
                screen: screen.arguments, hook: liveCheckHook, background: background
            )
        )
        let app = try await open(options.urls, configuration: configuration)
        let pid = app.processIdentifier
        try Data("\(pid)\n".utf8).write(to: paths.pidFile, options: .atomic)
        let opened = options.urls.isEmpty ? "" : ", opening \(options.urls.map(\.lastPathComponent).joined(separator: ", "))"
        console.line("launched \(paths.identity.executableName) pid \(pid) (\(options.appearance.rawValue)\(opened))")
        let finished = try await Waiter.until(timeout: Timing.launchTimeout) {
            app.isFinishedLaunching || NSRunningApplication(processIdentifier: pid)?.isFinishedLaunching == true
        }
        guard finished else { throw HarnessError.launchFailed("pid \(pid) did not finish launching") }
        try await ProcessSnapshotReader(tools: tools).requireNoConflicts(paths: paths, expectedPID: pid)
        AccessibilityEnhancer(console: console).enable(pid: pid)
        if !options.hides {
            _ = try await Waiter.until(timeout: Timing.windowTimeout) { !WindowLocator.windows(pid: pid).isEmpty }
        }
        return pid
    }

    /// Opens fixture URLs in the running copy `pid` (no new instance, no activation). If the system answers with
    /// another process, that process is quit (verified by bundle id) and the call refuses.
    func open(_ urls: [URL], inRunning pid: pid_t) async throws {
        try requirePreparedCopy()
        try requireFixtures(urls)
        guard !urls.isEmpty else { return }
        let configuration = NSWorkspace.OpenConfiguration()
        configuration.createsNewApplicationInstance = false
        configuration.activates = false
        configuration.addsToRecentItems = false
        let app = try await open(urls, configuration: configuration)
        guard app.processIdentifier == pid else {
            let stray = app.processIdentifier
            _ = try await CopyTerminator(identity: paths.identity, console: console, label: "open in copy")
                .quit(pid: stray)
            throw HarnessError.safetyRefusal("opening went to pid \(stray), not the copy's pid \(pid)")
        }
        console.line("opened \(urls.map(\.lastPathComponent).joined(separator: ", ")) in pid \(pid)")
    }

    private func open(
        _ urls: [URL],
        configuration: NSWorkspace.OpenConfiguration
    ) async throws -> NSRunningApplication {
        do {
            if urls.isEmpty {
                return try await NSWorkspace.shared.openApplication(at: paths.copyApp, configuration: configuration)
            }
            return try await NSWorkspace.shared.open(
                urls,
                withApplicationAt: paths.copyApp,
                configuration: configuration
            )
        } catch {
            throw HarnessError.launchFailed(error.localizedDescription)
        }
    }

    /// The copy's launch environment: always the fixture shell (`CopyShellGuard`, AUDIT3 run 7), so no shell of the
    /// copy can reach the real `claude` or `codex`; checked by `CopyShellProbe` before every launch.
    private func shellEnvironment(extra: [String: String]) async throws -> [String: String] {
        let fixture = FixtureShellWriter(paths: paths).fixture
        guard let environment = CopyShellGuard.launchEnvironment(extra: extra, fixture: fixture) else {
            throw HarnessError.safetyRefusal("a launch asked for its own shell variables: \(extra.keys.sorted())")
        }
        try await CopyShellProbe(paths: paths, tools: tools, console: console).require(environment: environment)
        return environment.merging(["ASAN_OPTIONS": "log_path=/tmp/asan-kite:abort_on_error=1:detect_container_overflow=0"]) { _, new in new }
    }

    private func requirePreparedCopy() throws {
        guard PlistReader.bundleID(at: paths.copyInfoPlist) == paths.identity.bundleID,
              paths.isInsideAgentFolder(paths.copyApp)
        else { throw HarnessError.safetyRefusal("\(paths.copyApp.path) is not the prepared copy") }
        try ProtectedFolderGuard(folders: .current()).require(paths.copyApp, role: "copy")
    }

    private func requireFixtures(_ urls: [URL]) throws {
        for url in urls {
            guard FixturePathPolicy.isFixture(url, paths: paths), FileManager.default.fileExists(atPath: url.path)
            else { throw HarnessError.notAFixture(url.path) }
            try ProtectedFolderGuard(folders: .current()).require(url, role: "fixture")
        }
    }
}
