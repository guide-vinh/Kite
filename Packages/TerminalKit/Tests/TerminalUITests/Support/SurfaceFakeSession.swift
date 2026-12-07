import AppKit
import CoreKit
import Foundation

/// A scripted `TerminalSession` for `TerminalSurface` tests: records start, terminate, appearance and actions, and
/// appends to `events` when the test fires its callbacks.
@MainActor
final class SurfaceFakeSession: TerminalSession {
    let id = UUID()
    let view: AnyObject
    var title = "zsh"
    private(set) var exitStatus: TerminalExitStatus?
    var onExit: (@MainActor (TerminalExitStatus) -> Void)?
    var onBell: (@MainActor () -> Void)?
    var onUserInput: (@MainActor () -> Void)?
    var onAgentSignal: (@MainActor (TerminalAgentSignal) -> Void)?
    var shellIntegrationStatus: ShellIntegrationStatus = .off
    var onShellIntegrationStatusChange: (@MainActor (ShellIntegrationStatus) -> Void)?
    var onShellCommand: (@MainActor (ShellCommand) -> Void)?
    var isAtSecretPrompt = false
    var hasPromptMarks = false
    var canMoveViewport = true
    /// Thrown by `start()` when set.
    var startError: TerminalError?
    /// Called inside `start()`, before it throws or returns (tests read the surface's state there).
    var onStart: (() -> Void)?
    /// The configuration the provider made the session with.
    var configuration: TerminalConfiguration?
    private(set) var startCount = 0
    private(set) var terminateCount = 0
    private(set) var appliedThemes: [TerminalTheme] = []
    private(set) var appliedFonts: [String] = []
    private(set) var appliedCursors: [TerminalCursorSetting] = []
    /// Every action the session was asked for, by name.
    private(set) var actions: [String] = []

    init(view: AnyObject = NSView()) {
        self.view = view
    }

    /// The shell ended: `onExit` runs, as a real session reports it.
    func simulateExit(_ status: TerminalExitStatus) {
        exitStatus = status
        onExit?(status)
    }

    func start() throws(TerminalError) {
        startCount += 1
        onStart?()
        if let startError {
            throw startError
        }
    }

    func terminate() {
        terminateCount += 1
    }

    func foregroundActivity() async -> TerminalForegroundActivity {
        .idle
    }

    func shellWorkingDirectory() async -> URL? {
        nil
    }

    func apply(theme: TerminalTheme) {
        appliedThemes.append(theme)
    }

    func apply(fontName: String, size: Double) {
        appliedFonts.append("\(fontName) \(size)")
    }

    func apply(cursor: TerminalCursorSetting) {
        appliedCursors.append(cursor)
    }

    func insert(text _: String) {}
    func holdStartupCommand() {}
    func replaceStartupCommand(with _: String) {}
    func releaseStartupCommand(typing _: Bool) {}
    func typeLine(_: String) {}
    func press(_: TerminalSessionKey) {}
    var isBracketedPasteOn: Bool {
        false
    }

    func jumpToPrompt(_ direction: TerminalPromptDirection) -> Bool {
        actions.append("jump \(direction)")
        return true
    }

    var supportsAgentTurns = true
    var hasAgentTurns = false

    func jumpToAgentTurn(_ direction: TerminalPromptDirection) -> Bool {
        actions.append("turn \(direction)")
        return true
    }

    func lastCommandOutput() -> String? {
        nil
    }

    func selectLastCommandOutput() -> Bool {
        actions.append("selectLastOutput")
        return false
    }

    func copyCleanSelection() -> Bool {
        actions.append("copyClean")
        return true
    }

    func moveViewport(_ move: TerminalScrollbackMove) -> Bool {
        actions.append("move \(move)")
        return canMoveViewport
    }

    func clearScrollback() {
        actions.append("clear")
    }

    func scrollbackText(maxLines _: Int, maxBytes _: Int) async -> String {
        ""
    }
}
