import AppKit
import CoreKit
import Foundation
@testable import Kite
import os
import ProcessKit
import TerminalKit
import Testing

/// Acceptance evidence: a REAL terminal session started the way the app starts it resolves `node`, `claude` and
/// `git` exactly like the user's login shell, and starts in the project folder.
///
/// Machine-independent: it compares the two shells' answers; a tool missing from the machine is an empty line in
/// both outputs and does not fail the test. Prints tool paths and `pwd` only, never environment variables.
@MainActor
struct TerminalEnvironmentMatchTests {
    private enum Constants {
        /// Longest wait for the shell's first output (rc files with nvm/conda can be slow).
        static let promptTimeout: Duration = .seconds(30)
        /// Pause after the first output so the line editor is set up before input arrives.
        static let settleDelay: Duration = .milliseconds(500)
        /// Longest wait for the in-app shell to run the probe and exit.
        static let exitTimeout: Duration = .seconds(60)
        /// Bound for the `$SHELL -l -i -c` reference run.
        static let loginShellTimeout: Duration = .seconds(60)
        /// A realistic terminal size, so the line editor has room for the probe line.
        static let viewFrame = NSRect(x: 0, y: 0, width: 900, height: 500)
        static let fontSize = 13.0
        static let sectionSeparator = "--\n"
        static let expectedSections = 4
    }

    /// node | claude | git --version | physical working directory, separated by `--` lines.
    private static let probe =
        #"{ command -v node; echo "--"; command -v claude; echo "--"; git --version; echo "--"; pwd -P; }"#

    @Test func inAppTerminalMatchesLoginShell() async throws {
        let logger = Logger(subsystem: "kite.tests", category: "TerminalEnvironmentMatchTests")
        let processEnvironment = ProcessInfo.processInfo.environment
        let runner = FoundationProcessRunner(logger: logger)
        let resolver = LoginShellResolver(
            environment: processEnvironment,
            accountShellPath: { LoginShellResolver.accountShellPath() }
        )
        let environment = await LoginShellEnvironmentProvider(
            runner: runner,
            shellResolver: resolver,
            baseEnvironment: processEnvironment,
            logger: logger
        ).resolve()
        print("Environment source: \(environment.source)")
        let shell = try #require(environment.shell)

        let directory = try makeTemporaryDirectory()
        defer {
            // Best-effort cleanup of this test's temp folder; a failure must not mask the result.
            try? FileManager.default.removeItem(at: directory)
        }
        let inAppFile = directory.appending(path: "in-app.txt")
        let loginShellFile = directory.appending(path: "login-shell.txt")

        try await runInAppTerminal(environment: environment, directory: directory, output: inAppFile)
        let result = try await runner.run(
            executable: shell,
            arguments: ["-l", "-i", "-c", "\(Self.probe) > \(quoted(loginShellFile)) 2>&1"],
            environment: processEnvironment,
            currentDirectory: directory,
            timeout: Constants.loginShellTimeout
        )
        #expect(result.succeeded, "login shell reference run ended with \(result.status)")

        let inApp = try sections(of: inAppFile)
        let loginShell = try sections(of: loginShellFile)
        print("in-app      node=\(inApp[0]) | claude=\(inApp[1]) | git=\(inApp[2]) | pwd=\(inApp[3])")
        print(
            "login shell node=\(loginShell[0]) | claude=\(loginShell[1]) | git=\(loginShell[2]) | pwd=\(loginShell[3])"
        )

        #expect(try inApp[3] == physicalPath(of: directory))
        #expect(inApp[0] == loginShell[0], "node differs")
        #expect(inApp[1] == loginShell[1], "claude differs")
        #expect(inApp[2] == loginShell[2], "git differs")
        #expect(inApp[2].hasPrefix("git version"))
    }

    /// Starts a real session like the app does, types the probe, and waits until the shell has exited.
    private func runInAppTerminal(environment: ShellEnvironment, directory: URL, output: URL) async throws {
        let configuration = TerminalConfiguration(
            workingDirectory: directory,
            shellEnvironment: environment,
            fontName: TerminalConfigurationFactory.systemMonospacedFontName(size: Constants.fontSize),
            fontSize: Constants.fontSize
        )
        let session = SwiftTermSessionProvider(loggerFactory: LoggerFactory(subsystem: "kite.tests"))
            .makeSession(configuration: configuration)
        defer { session.terminate() }
        let view = try #require(session.view as? NSView)
        view.frame = Constants.viewFrame
        let input = try #require(session.view as? NSTextInputClient)
        try session.start()

        let prompted = await waitUntil(timeout: Constants.promptTimeout) { input.selectedRange().location > 0 }
        print("Shell printed its first output before typing: \(prompted)")
        try await Task.sleep(for: Constants.settleDelay)
        let line = "\(Self.probe) > \(quoted(output)) 2>&1; exit\r"
        input.insertText(line, replacementRange: NSRange(location: NSNotFound, length: 0))

        let exited = await waitUntil(timeout: Constants.exitTimeout) { session.exitStatus != nil }
        try #require(exited, "the in-app shell did not exit within \(Constants.exitTimeout)")
        print("In-app shell exit status: \(String(describing: session.exitStatus))")
    }

    private func makeTemporaryDirectory() throws -> URL {
        let directory = FileManager.default.temporaryDirectory
            .appending(path: "kite-env-match-\(UUID().uuidString)", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        return directory
    }

    /// Single-quoted for the shell (temp paths contain no single quotes; checked).
    private func quoted(_ url: URL) -> String {
        let path = url.path(percentEncoded: false)
        #expect(!path.contains("'"))
        return "'\(path)'"
    }

    /// The fully resolved path, like `pwd -P`. `URL.resolvingSymlinksInPath()` is not usable here: it maps
    /// `/private/var/...` back to `/var/...`, while `pwd -P` reports `/private/var/...`.
    private func physicalPath(of url: URL) throws -> String {
        let resolved = try #require(realpath(url.path(percentEncoded: false), nil))
        defer { free(resolved) }
        return String(cString: resolved)
    }

    /// The four probe answers, each without its trailing newline ("" when the tool is missing).
    private func sections(of file: URL) throws -> [String] {
        let text = try String(contentsOf: file, encoding: .utf8)
        let parts = text.components(separatedBy: Constants.sectionSeparator).map {
            $0.trimmingCharacters(in: .newlines)
        }
        try #require(parts.count == Constants.expectedSections, "unexpected probe output in \(file.lastPathComponent)")
        return parts
    }
}
