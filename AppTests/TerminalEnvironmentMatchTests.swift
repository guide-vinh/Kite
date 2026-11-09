import AppKit
import CoreKit
import Foundation
@testable import Kite
import os
import ProcessKit
import TerminalKit
import Testing

/// Acceptance evidence: a REAL terminal session started the way the app starts it resolves executables exactly like
/// the login shell, and starts in the project folder. Runs once per engine through the app's engine switch
/// (TE-MIG-03): SwiftTerm and Kite's own terminal must give the same answers.
///
/// Machine-independent: the shell (`zsh`, else `sh`) is located on the system default search path, HOME is a temp
/// folder whose rc files (`.zshrc` and `.profile`) prepend a marker folder holding `kite-marker-tool` to PATH, and
/// nothing reads the developer's rc files, global config or tools. The environment is captured with the app's
/// `LoginShellEnvironmentProvider`; the rc files are then emptied before the in-app session starts, so the marker can
/// only come from the captured environment. Prints the marker path and `pwd` only, never environment variables.
@MainActor
struct TerminalEnvironmentMatchTests {
    private enum Constants {
        /// Longest wait for the shell to run the readiness line.
        static let promptTimeout: Duration = .seconds(30)
        /// How long one readiness line may take before it is typed again (input typed before the shell runs may be
        /// dropped: Kite's session drops input until its spawn has returned).
        static let readyRetryInterval: Duration = .milliseconds(500)
        /// Pause after the shell answered so the line editor is set up before the probe arrives.
        static let settleDelay: Duration = .milliseconds(500)
        static let readyFile = "ready"
        /// Longest wait for the in-app shell to run the probe and exit.
        static let exitTimeout: Duration = .seconds(60)
        /// Bound for the `$SHELL -l -i -c` reference run.
        static let loginShellTimeout: Duration = .seconds(60)
        /// A realistic terminal size, so the line editor has room for the probe line.
        static let viewFrame = NSRect(x: 0, y: 0, width: 900, height: 500)
        static let fontSize = 13.0
        static let sectionSeparator = "--\n"
        static let expectedSections = 2
        static let markerTool = "kite-marker-tool"
        /// Preferred shells, in order, looked up on the system default search path.
        static let shellNames = ["zsh", "sh"]
        static let rcFiles = [".zshrc", ".profile"]
        static let executablePermissions = 0o755
    }

    /// The marker tool's path | the physical working directory, separated by a `--` line.
    private static let probe = #"{ command -v \#(Constants.markerTool); echo "--"; pwd -P; }"#

    @Test(arguments: TerminalEngineChoice.allCases)
    func inAppTerminalMatchesLoginShell(engine: TerminalEngineChoice) async throws {
        let sandbox = try Sandbox()
        defer {
            // Best-effort cleanup of this test's temp folder; a failure must not mask the result.
            try? FileManager.default.removeItem(at: sandbox.root)
        }
        let shell = try Self.locateShell()
        let logger = Logger(subsystem: "kite.tests", category: "TerminalEnvironmentMatchTests")
        let runner = FoundationProcessRunner(logger: logger)
        let environment = await LoginShellEnvironmentProvider(
            runner: runner,
            shellResolver: LoginShellResolver(environment: ["SHELL": shell.path], accountShellPath: { nil }),
            inheritedEnvironment: [:],
            systemValues: sandbox.systemValues,
            logger: logger
        ).resolve()
        #expect(environment.source == .loginShell, "the login shell capture fell back")
        let path = try #require(environment.variables["PATH"])
        #expect(path.split(separator: ":").contains { $0 == sandbox.markerDirectory })

        let reference = try await runReference(shell: shell, sandbox: sandbox, runner: runner)
        #expect(reference[0] == sandbox.markerToolPath)

        try sandbox.emptyRCFiles()
        try await runInAppTerminal(engine: engine, environment: environment, sandbox: sandbox)
        let inApp = try sections(of: sandbox.inAppOutput)
        print("\(engine): reference marker=\(reference[0]) | in-app marker=\(inApp[0]) | in-app pwd=\(inApp[1])")
        #expect(inApp[0] == reference[0], "the in-app shell resolves the marker tool differently")
        #expect(try inApp[1] == physicalPath(of: sandbox.project))
    }

    /// `$SHELL -l -i -c probe` in the same clean environment the provider uses, with the rc files present.
    private func runReference(shell: URL, sandbox: Sandbox, runner: some ProcessRunner) async throws -> [String] {
        let result = try await runner.run(
            executable: shell,
            arguments: ["-l", "-i", "-c", "\(Self.probe) > \(quoted(sandbox.referenceOutput)) 2>&1"],
            environment: sandbox.cleanEnvironment(shell: shell),
            currentDirectory: sandbox.project,
            timeout: Constants.loginShellTimeout
        )
        #expect(result.succeeded, "login shell reference run ended with \(result.status)")
        return try sections(of: sandbox.referenceOutput)
    }

    /// Starts a real session like the app does (the app's engine switch over both real providers), waits until the
    /// shell runs typed input, types the probe, and waits until the shell has exited.
    private func runInAppTerminal(
        engine: TerminalEngineChoice, environment: ShellEnvironment, sandbox: Sandbox
    ) async throws {
        let configuration = TerminalConfiguration(
            workingDirectory: sandbox.project,
            shellEnvironment: environment,
            fontName: TerminalConfigurationFactory.systemMonospacedFontName(size: Constants.fontSize),
            fontSize: Constants.fontSize
        )
        let session = Self.provider(engine: engine).makeSession(configuration: configuration)
        defer { session.terminate() }
        let view = try #require(session.view as? NSView)
        view.frame = Constants.viewFrame
        let input = try #require(session.view as? NSTextInputClient)
        try session.start()

        try await waitUntilShellRunsInput(input, readyFile: sandbox.root.appending(path: Constants.readyFile))
        try await Task.sleep(for: Constants.settleDelay)
        let line = "\(Self.probe) > \(quoted(sandbox.inAppOutput)) 2>&1; exit\r"
        input.insertText(line, replacementRange: NSRange(location: NSNotFound, length: 0))

        let exited = await waitUntil(timeout: Constants.exitTimeout) { session.exitStatus != nil }
        try #require(exited, "the in-app shell did not exit within \(Constants.exitTimeout)")
    }

    /// The app's switching provider fixed to `engine`, over the real SwiftTerm and Kite providers.
    private static func provider(engine: TerminalEngineChoice) -> EngineSwitchingTerminalSessionProvider {
        let loggerFactory = LoggerFactory(subsystem: "kite.tests")
        return EngineSwitchingTerminalSessionProvider(
            swiftTerm: SwiftTermSessionProvider(loggerFactory: loggerFactory),
            kite: KiteTerminalSessionProvider(loggerFactory: loggerFactory),
            engine: { engine }
        )
    }

    /// Types a line that creates `readyFile` until the shell has run it (engine-independent: no screen reading).
    /// Repeats are harmless: each one only truncates the same empty file.
    private func waitUntilShellRunsInput(_ input: NSTextInputClient, readyFile: URL) async throws {
        let line = ": > \(quoted(readyFile))\r"
        let path = readyFile.path(percentEncoded: false)
        let deadline = ContinuousClock.now.advanced(by: Constants.promptTimeout)
        while ContinuousClock.now < deadline {
            input.insertText(line, replacementRange: NSRange(location: NSNotFound, length: 0))
            let ran = await waitUntil(timeout: Constants.readyRetryInterval) {
                FileManager.default.fileExists(atPath: path)
            }
            if ran {
                return
            }
        }
        Issue.record("the in-app shell did not run typed input within \(Constants.promptTimeout)")
    }

    /// `zsh`, else `sh`, from the system default search path (`confstr(_CS_PATH)`), never a literal path.
    private static func locateShell() throws -> URL {
        let searchPath = try #require(LoginShellSystemValues.live().defaultSearchPath())
        let system = ShellEnvironment(shell: nil, variables: ["PATH": searchPath], source: .loginShell)
        let locator = PathExecutableLocator()
        return try #require(Constants.shellNames.lazy.compactMap { locator.locate($0, in: system) }.first)
    }

    /// Single-quoted for the shell (temp paths contain no single quotes; checked).
    private func quoted(_ url: URL) -> String {
        let path = url.path(percentEncoded: false)
        #expect(!path.contains("'"))
        return "'\(path)'"
    }

    /// The fully resolved path, like `pwd -P` (`/private/var/...`, not `/var/...`).
    private func physicalPath(of url: URL) throws -> String {
        let resolved = try #require(realpath(url.path(percentEncoded: false), nil))
        defer { free(resolved) }
        return String(cString: resolved)
    }

    /// The probe answers, each without its trailing newline ("" when the tool is not found).
    private func sections(of file: URL) throws -> [String] {
        let text = try String(contentsOf: file, encoding: .utf8)
        let parts = text.components(separatedBy: Constants.sectionSeparator).map {
            $0.trimmingCharacters(in: .newlines)
        }
        try #require(parts.count == Constants.expectedSections, "unexpected probe output in \(file.lastPathComponent)")
        return parts
    }

    /// The temp folder: `home/` with the rc files, `home/marker-bin/kite-marker-tool`, `project/`, and the outputs.
    private struct Sandbox {
        let root: URL
        let home: URL
        let project: URL
        /// Physical path of the marker folder, as written into the rc files.
        let markerDirectory: String
        let referenceOutput: URL
        let inAppOutput: URL

        var markerToolPath: String {
            markerDirectory + "/" + Constants.markerTool
        }

        init() throws {
            let manager = FileManager.default
            let created = manager.temporaryDirectory
                .appending(path: "kite-env-match-\(UUID().uuidString)", directoryHint: .isDirectory)
            try manager.createDirectory(at: created, withIntermediateDirectories: true)
            let rootPath = try Self.physicalPath(created)
            root = URL(filePath: rootPath, directoryHint: .isDirectory)
            home = root.appending(path: "home", directoryHint: .isDirectory)
            project = root.appending(path: "project", directoryHint: .isDirectory)
            markerDirectory = rootPath + "/home/marker-bin"
            for directory in [home, project, URL(filePath: markerDirectory, directoryHint: .isDirectory)] {
                try manager.createDirectory(at: directory, withIntermediateDirectories: true)
            }
            referenceOutput = root.appending(path: "login-shell.txt")
            inAppOutput = root.appending(path: "in-app.txt")
            try writeMarkerTool()
            try writeRCFiles("export PATH='\(markerDirectory)':\"$PATH\"\n")
        }

        /// The provider's system values with HOME in the sandbox (TMPDIR, search path and locale from the system).
        var systemValues: LoginShellSystemValues {
            let live = LoginShellSystemValues.live()
            let home = home.path(percentEncoded: false)
            return LoginShellSystemValues(
                accountHome: { home },
                accountUserName: live.accountUserName,
                temporaryDirectory: live.temporaryDirectory,
                defaultSearchPath: live.defaultSearchPath,
                locale: live.locale,
                localeAvailability: live.localeAvailability
            )
        }

        /// A clean, launchd-like environment like the provider's base environment.
        func cleanEnvironment(shell: URL) -> [String: String] {
            let values = systemValues
            var environment = ["HOME": home.path(percentEncoded: false), "SHELL": shell.path(percentEncoded: false)]
            environment["PATH"] = values.defaultSearchPath()
            environment["TMPDIR"] = values.temporaryDirectory()
            environment["USER"] = values.accountUserName()
            environment["LOGNAME"] = values.accountUserName()
            return environment
        }

        /// Empties (does not delete) the rc files: zsh offers its new-user menu when no startup file exists.
        func emptyRCFiles() throws {
            try writeRCFiles("")
        }

        private func writeRCFiles(_ contents: String) throws {
            for name in Constants.rcFiles {
                try contents.write(to: home.appending(path: name), atomically: true, encoding: .utf8)
            }
        }

        private func writeMarkerTool() throws {
            let tool = URL(filePath: markerToolPath)
            // Only found by `command -v` (never run), so it needs the executable bit, not an interpreter line.
            try "exit 0\n".write(to: tool, atomically: true, encoding: .utf8)
            try FileManager.default.setAttributes(
                [.posixPermissions: Constants.executablePermissions],
                ofItemAtPath: tool.path(percentEncoded: false)
            )
        }

        private static func physicalPath(_ url: URL) throws -> String {
            let resolved = try #require(realpath(url.path(percentEncoded: false), nil))
            defer { free(resolved) }
            return String(cString: resolved)
        }
    }
}
