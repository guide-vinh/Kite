import CoreKit
import Foundation
@testable import TerminalKit
import Testing

/// One real session, on either engine and on zsh or bash, in a temp folder that holds the shell's only startup file.
/// `claude` on the session's PATH is a copy of the system `sleep`, never a real tool: the startup file puts its folder
/// first on PATH (after the system startup files ran), so a tool of that name installed on the machine cannot start.
@MainActor
final class StartupCommandHarness {
    static let prompt = "KITEPROMPT> "
    private static let controlC = "\u{3}"
    private static let standInName = "claude"

    let directory: URL
    /// The session's working directory, distinct from `HOME`.
    let project: URL
    private let session: any TerminalSession
    private let gate: TerminalStartupCommandGate
    private let beginSession: @MainActor () async throws -> Void
    private let beginWithoutWaiting: @MainActor () throws -> Void
    private let readScreen: @MainActor () -> String
    private let send: @MainActor (String) -> Void
    private(set) var userInputCount = 0

    init(
        engine: StartupCommandEngine,
        shell: StartupCommandShell,
        startupCommand: String?,
        startupFileLines: [String] = []
    ) throws {
        directory = try TerminalTestSupport.makeTemporaryDirectory()
        project = directory.appending(path: "project", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: project, withIntermediateDirectories: true)
        let configuration = try Self.configuration(
            directory: directory, project: project, shell: shell, startupCommand: startupCommand
        )
        try Self.writeStartupFile(in: directory, shell: shell, extraLines: startupFileLines)
        switch engine {
        case .swiftTerm:
            let session = TerminalTestSupport.makeSession(configuration)
            self.session = session
            gate = session.startupCommandGate
            beginSession = { try session.start() }
            beginWithoutWaiting = { try session.start() }
            readScreen = { Self.screen(of: session) }
            send = { session.terminalView.send(txt: $0) }
        case .kite:
            let session = KiteSessionTestSupport.makeSession(configuration)
            self.session = session
            gate = session.startupCommandGate
            beginSession = { try await KiteSessionTestSupport.startAndWait(session) }
            beginWithoutWaiting = { try session.start() }
            readScreen = { KiteSessionTestSupport.screenText(of: session) }
            send = { session.gridView.send(Array($0.utf8)) }
        }
        session.onUserInput = { [weak self] in self?.userInputCount += 1 }
    }

    private static func configuration(
        directory: URL,
        project: URL,
        shell: StartupCommandShell,
        startupCommand: String?
    ) throws -> TerminalConfiguration {
        let base = try TerminalTestSupport.isolatedConfiguration(
            directory: directory, shell: systemExecutable(shell.executableName)
        )
        return TerminalConfiguration(
            workingDirectory: project,
            shellEnvironment: base.shellEnvironment,
            fontName: base.fontName,
            fontSize: base.fontSize,
            environmentOverrides: base.environmentOverrides,
            startupCommand: startupCommand
        )
    }

    /// The test's only startup file: a known prompt, the stand-in first on PATH, then the test's own lines.
    private static func writeStartupFile(
        in directory: URL,
        shell: StartupCommandShell,
        extraLines: [String]
    ) throws {
        let binDirectory = directory.appending(path: "bin", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: binDirectory, withIntermediateDirectories: true)
        let standIn = binDirectory.appending(path: standInName)
        try FileManager.default.copyItem(at: systemExecutable("sleep"), to: standIn)
        try signAdHoc(standIn)
        let lines = [
            "export PATH=\"\(binDirectory.path(percentEncoded: false)):$PATH\"",
            "PS1='\(prompt)'",
        ] + extraLines
        try Data((lines.joined(separator: "\n") + "\n").utf8)
            .write(to: directory.appending(path: shell.startupFileName))
    }

    /// A copied system binary is killed at launch unless it is signed again where it lies. A script cannot stand in:
    /// the session detects the tool by the path of the running executable, which would be the interpreter's.
    private static func signAdHoc(_ file: URL) throws {
        let process = Process()
        process.executableURL = try systemExecutable("codesign")
        process.arguments = ["--sign", "-", "--force", file.path(percentEncoded: false)]
        process.standardError = FileHandle.nullDevice
        try process.run()
        process.waitUntilExit()
        try #require(process.terminationStatus == 0, "codesign status \(process.terminationStatus)")
    }

    private static func systemExecutable(_ name: String) throws -> URL {
        let found = try TerminalTestSupport.systemDefaultPath().split(separator: ":")
            .map { URL(filePath: String($0), directoryHint: .isDirectory).appending(path: name) }
            .first { FileManager.default.isExecutableFile(atPath: $0.path(percentEncoded: false)) }
        return try #require(found)
    }

    private static func screen(of session: SwiftTermSession) -> String {
        let terminal = session.terminalView.getTerminal()
        return (0 ..< terminal.rows)
            .map { row in
                String((0 ..< terminal.cols).map { terminal.getCharacter(col: $0, row: row) ?? " " })
            }
            .joined(separator: "\n")
    }

    // MARK: Actions

    func start() async throws {
        try await beginSession()
    }

    /// For a shell that exits at once: its exit can reach the session before the spawn returned, so the session may
    /// never be seen running.
    func startWithoutWaiting() throws {
        try beginWithoutWaiting()
    }

    func terminate() {
        session.terminate()
    }

    /// Ends the shell if it still runs and removes the temp folder.
    func tearDown() {
        session.terminate()
        // `try?` is deliberate: cleanup failure must not mask the test result; the OS purges temp dirs.
        try? FileManager.default.removeItem(at: directory)
    }

    func typeLine(_ line: String) {
        send(line + "\r")
    }

    func typeControlC() {
        send(Self.controlC)
    }

    // MARK: Observations

    var screen: String {
        readScreen()
    }

    var exitStatus: TerminalExitStatus? {
        session.exitStatus
    }

    var isCommandPending: Bool {
        gate.isPending
    }

    func foregroundActivity() async -> TerminalForegroundActivity {
        await session.foregroundActivity()
    }

    func waitForScreen(_ marker: String) async throws -> Bool {
        try await TerminalTestSupport.waitUntil { screen.contains(marker) }
    }

    func waitForExit() async throws -> Bool {
        try await TerminalTestSupport.waitUntil { exitStatus != nil }
    }

    func waitForDelivery() async throws -> Bool {
        try await TerminalTestSupport.waitUntil { !isCommandPending }
    }

    /// Waits until `matches` accepts the foreground activity, at most `TerminalTestSupport.pollLimit` looks.
    func waitForActivity(_ matches: (TerminalForegroundActivity) -> Bool) async throws -> Bool {
        for _ in 0 ..< TerminalTestSupport.pollLimit {
            if await matches(foregroundActivity()) {
                return true
            }
            try await Task.sleep(for: TerminalTestSupport.pollInterval)
        }
        return await matches(foregroundActivity())
    }

    /// The contents of a file in the project folder; `nil` while it does not exist.
    func projectFile(_ name: String) throws -> String? {
        let file = project.appending(path: name)
        guard FileManager.default.fileExists(atPath: file.path(percentEncoded: false)) else {
            return nil
        }
        return try String(contentsOf: file, encoding: .utf8)
    }

    func waitForProjectFile(_ name: String) async throws -> String? {
        _ = try await TerminalTestSupport.waitUntil { (try? projectFile(name)) != nil }
        return try projectFile(name)
    }
}
