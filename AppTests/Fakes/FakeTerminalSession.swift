import AppKit
import CoreKit
import Foundation
import Observation

/// Scripted `TerminalSession`: records `start`/`terminate`, can throw on start, can simulate the shell's exit.
@MainActor
@Observable
final class FakeTerminalSession: TerminalSession {
    let id = UUID()
    var title: String
    private(set) var exitStatus: TerminalExitStatus?
    @ObservationIgnored var onExit: (@MainActor (TerminalExitStatus) -> Void)? {
        didSet { onCallbackSet?("onExit") }
    }

    @ObservationIgnored var onBell: (@MainActor () -> Void)? {
        didSet { onCallbackSet?("onBell") }
    }

    @ObservationIgnored var onUserInput: (@MainActor () -> Void)? {
        didSet { onCallbackSet?("onUserInput") }
    }

    @ObservationIgnored var onAgentSignal: (@MainActor (TerminalAgentSignal) -> Void)? {
        didSet { onCallbackSet?("onAgentSignal") }
    }

    /// Scripted by the test (`simulateShellIntegrationStatus`); `.off` by default.
    private(set) var shellIntegrationStatus: ShellIntegrationStatus = .off
    @ObservationIgnored var onShellIntegrationStatusChange: (@MainActor (ShellIntegrationStatus) -> Void)? {
        didSet { onCallbackSet?("onShellIntegrationStatusChange") }
    }

    @ObservationIgnored var onShellCommand: (@MainActor (ShellCommand) -> Void)? {
        didSet { onCallbackSet?("onShellCommand") }
    }

    /// Every text passed to `insert(text:)`, in order.
    @ObservationIgnored private(set) var insertedTexts: [String] = []
    /// `holdStartupCommand()` is in effect.
    @ObservationIgnored private(set) var isStartupCommandHeld = false
    /// The last `replaceStartupCommand(with:)`.
    @ObservationIgnored private(set) var replacedStartupCommand: String?
    /// Every `releaseStartupCommand(typing:)`, in order.
    @ObservationIgnored private(set) var startupCommandReleases: [Bool] = []
    /// Every line passed to `typeLine(_:)`, in order.
    @ObservationIgnored private(set) var typedLines: [String] = []
    @ObservationIgnored let view: AnyObject
    /// Told the name of each callback above when it is set (the wiring order test); `nil` by default.
    @ObservationIgnored var onCallbackSet: (@MainActor (String) -> Void)?
    /// Called at the start of `start()` (the wiring order test); `nil` by default.
    @ObservationIgnored var onStart: (@MainActor () -> Void)?
    /// Thrown by `start()` when set.
    @ObservationIgnored var startError: TerminalError?
    @ObservationIgnored private(set) var startCount = 0
    @ObservationIgnored private(set) var terminateCount = 0
    /// Set by `FakeTerminalSessionProvider` to the configuration the session was made with.
    @ObservationIgnored var configuration: TerminalConfiguration?
    /// Every theme passed to `apply(theme:)`, in order.
    @ObservationIgnored private(set) var appliedThemes: [TerminalTheme] = []
    /// Every font passed to `apply(fontName:size:)`, in order.
    @ObservationIgnored private(set) var appliedFonts: [AppliedFont] = []
    /// Every cursor passed to `apply(cursor:)`, in order.
    @ObservationIgnored private(set) var appliedCursors: [TerminalCursorSetting] = []
    /// Also called by `apply(cursor:)` (snapshots forward it to a real terminal view).
    @ObservationIgnored var onApplyCursor: ((TerminalCursorSetting) -> Void)?
    /// Also called by `apply(theme:)` (snapshots forward it to a real terminal view).
    @ObservationIgnored var onApplyTheme: ((TerminalTheme) -> Void)?
    /// Also called by `apply(fontName:size:)` (snapshots forward it to a real terminal view).
    @ObservationIgnored var onApplyFont: ((String, Double) -> Void)?
    /// What `foregroundActivity()` reports (scripted by the test).
    @ObservationIgnored var foregroundActivityResult: TerminalForegroundActivity = .idle
    /// Runs inside `foregroundActivity()`, once the answer is taken: what changes between a probe and its use.
    @ObservationIgnored var onForegroundProbe: (@MainActor () -> Void)?
    /// The shell's jobs `closingActivity()` reports while the foreground is idle (`ShellJobReporting`, FIXBASICS).
    @ObservationIgnored var shellJobsResult: TerminalForegroundActivity = .idle
    /// How often `foregroundActivity()` was asked.
    @ObservationIgnored private(set) var foregroundProbeCount = 0
    /// What `agentProcess()` reports (`AgentProcessReporting`, step 52; scripted by the test, `nil`: none).
    @ObservationIgnored var agentProcessResult: AgentProcessIdentity?
    /// How often `agentProcess()` was asked.
    @ObservationIgnored var agentProcessCount = 0
    /// What `runsDetachedCommand()` reports (`AgentCommandReporting`, UPDATEWAIT; scripted by the test).
    @ObservationIgnored var runsDetachedCommandResult = false
    /// What `isAtSecretPrompt` reports (scripted by the test).
    @ObservationIgnored var isAtSecretPromptResult = false
    /// How often `isAtSecretPrompt` was read.
    @ObservationIgnored private(set) var secretPromptReadCount = 0

    var isAtSecretPrompt: Bool {
        secretPromptReadCount += 1
        return isAtSecretPromptResult
    }

    /// - Parameter view: a real `NSView` by default; pass any other object to simulate an unsupported view.
    init(title: String = "zsh", view: AnyObject = NSView(), startError: TerminalError? = nil) {
        self.title = title
        self.view = view
        self.startError = startError
    }

    func start() throws(TerminalError) {
        onStart?()
        startCount += 1
        if let startError {
            throw startError
        }
    }

    func terminate() {
        terminateCount += 1
    }

    func foregroundActivity() async -> TerminalForegroundActivity {
        foregroundProbeCount += 1
        let answer = foregroundActivityResult
        onForegroundProbe?()
        return answer
    }

    /// What `shellWorkingDirectory()` reports (scripted by the test; `nil`: unreadable).
    @ObservationIgnored var shellWorkingDirectoryResult: URL?
    /// When set, `shellWorkingDirectory()` waits this long before answering (a read that hangs past the timeout).
    @ObservationIgnored var shellWorkingDirectoryDelay: Duration?
    @ObservationIgnored private(set) var shellWorkingDirectoryReadCount = 0

    func shellWorkingDirectory() async -> URL? {
        shellWorkingDirectoryReadCount += 1
        if let shellWorkingDirectoryDelay {
            // A cancelled sleep only ends the wait early; the scripted answer is returned either way.
            try? await Task.sleep(for: shellWorkingDirectoryDelay)
        }
        return shellWorkingDirectoryResult
    }

    func apply(theme: TerminalTheme) {
        appliedThemes.append(theme)
        onApplyTheme?(theme)
    }

    func apply(fontName: String, size: Double) {
        appliedFonts.append(AppliedFont(name: fontName, size: size))
        onApplyFont?(fontName, size)
    }

    func apply(cursor: TerminalCursorSetting) {
        appliedCursors.append(cursor)
        onApplyCursor?(cursor)
    }

    func insert(text: String) {
        insertedTexts.append(text)
        inputs.append(.text(text))
        if answersInsertWithOutput {
            onAgentSignal?(.output)
        }
    }

    /// Whether an inserted text makes the "program" print at once (`.output`), as Claude Code redraws after a paste.
    @ObservationIgnored var answersInsertWithOutput = false

    /// Every key passed to `press(_:)`, in order.
    @ObservationIgnored private(set) var pressedKeys: [TerminalSessionKey] = []
    /// Inserted texts and pressed keys together, in the order they came (CHATSEND: paste, then Return).
    @ObservationIgnored private(set) var inputs: [FakeTerminalInput] = []

    /// What `isBracketedPasteOn` reports (scripted by the test); on by default, as Claude Code sets it.
    @ObservationIgnored var isBracketedPasteOn = true

    func press(_ key: TerminalSessionKey) {
        pressedKeys.append(key)
        inputs.append(.key(key))
    }

    func holdStartupCommand() {
        isStartupCommandHeld = true
    }

    func replaceStartupCommand(with line: String) {
        replacedStartupCommand = line
    }

    func releaseStartupCommand(typing: Bool) {
        isStartupCommandHeld = false
        startupCommandReleases.append(typing)
    }

    func typeLine(_ line: String) {
        typedLines.append(line)
    }

    /// Whether the startup command would be typed: there is one, and no hold dropped it (or holds it still).
    var typesStartupCommand: Bool {
        configuration?.startupCommand != nil && !isStartupCommandHeld && startupCommandReleases.last != false
    }

    // MARK: Command blocks (brief 49 Peer 4)

    /// Scripted by the test; `false` by default.
    @ObservationIgnored var hasPromptMarks = false
    /// What `jumpToPrompt(_:)` answers, and every direction it was asked for, in order.
    @ObservationIgnored var jumpResult = true
    @ObservationIgnored private(set) var jumps: [TerminalPromptDirection] = []
    /// What `lastCommandOutput()` answers; `selectLastCommandOutput()` answers whether it is non-nil.
    @ObservationIgnored var lastOutput: String?
    @ObservationIgnored private(set) var selectOutputCount = 0
    @ObservationIgnored private(set) var clearCount = 0
    /// What `copyCleanSelection()` answers, and how often it was called (step 50 A11).
    @ObservationIgnored var copyCleanResult = false
    @ObservationIgnored private(set) var copyCleanCount = 0

    func jumpToPrompt(_ direction: TerminalPromptDirection) -> Bool {
        jumps.append(direction)
        return jumpResult
    }

    /// G7: scripted by the test; the Kite engine's answers by default.
    @ObservationIgnored var supportsAgentTurns = true
    @ObservationIgnored var hasAgentTurns = false
    /// Every direction `jumpToAgentTurn(_:)` was asked for, in order; it answers `agentTurnJumpResult`.
    @ObservationIgnored var agentTurnJumpResult = true
    @ObservationIgnored private(set) var agentTurnJumps: [TerminalPromptDirection] = []

    func jumpToAgentTurn(_ direction: TerminalPromptDirection) -> Bool {
        agentTurnJumps.append(direction)
        return agentTurnJumpResult
    }

    func lastCommandOutput() -> String? {
        lastOutput
    }

    func selectLastCommandOutput() -> Bool {
        selectOutputCount += 1
        return lastOutput != nil
    }

    func clearScrollback() {
        clearCount += 1
    }

    func copyCleanSelection() -> Bool {
        copyCleanCount += 1
        return copyCleanResult
    }

    // MARK: Scrollback keys (KX-03)

    /// Scripted by the test (the alternate screen sets `false`); `true` by default, as a new shell's main screen.
    @ObservationIgnored var canMoveViewport = true
    /// Every move asked for, in order; each answers `canMoveViewport`.
    @ObservationIgnored private(set) var viewportMoves: [TerminalScrollbackMove] = []

    func moveViewport(_ move: TerminalScrollbackMove) -> Bool {
        viewportMoves.append(move)
        return canMoveViewport
    }

    // MARK: Scrollback restore (brief 49 Peer 5)

    /// What `scrollbackText(maxLines:maxBytes:)` returns (scripted by the test), and every limit pair asked for.
    @ObservationIgnored var scrollbackTextResult = ""
    @ObservationIgnored private(set) var scrollbackTextRequests: [(maxLines: Int, maxBytes: Int)] = []

    func scrollbackText(maxLines: Int, maxBytes: Int) async -> String {
        scrollbackTextRequests.append((maxLines, maxBytes))
        return scrollbackTextResult
    }

    func simulateShellIntegrationStatus(_ status: ShellIntegrationStatus) {
        shellIntegrationStatus = status
        onShellIntegrationStatusChange?(status)
    }

    func simulateShellCommand(_ command: ShellCommand) {
        onShellCommand?(command)
    }

    func simulateBell() {
        onBell?()
    }

    func simulateUserInput() {
        onUserInput?()
    }

    /// What an engine reports after parsing OSC 9 / 777, or `.output` after a chunk.
    func simulateAgentSignal(_ signal: TerminalAgentSignal) {
        onAgentSignal?(signal)
    }

    /// Ends the "shell" as the real session would: sets `exitStatus`, then calls `onExit` once.
    func simulateExit(_ status: TerminalExitStatus) {
        exitStatus = status
        onExit?(status)
    }
}
