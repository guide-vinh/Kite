import CoreKit
import TerminalCore

/// Shell integration (brief 49 Peer 1, FR-TERM-19) and inserted text on Kite's own terminal.
public extension KiteTerminalSession {
    var shellIntegrationStatus: ShellIntegrationStatus {
        shellIntegration.status
    }

    var onShellIntegrationStatusChange: (@MainActor (ShellIntegrationStatus) -> Void)? {
        get { shellIntegration.onStatusChange }
        set { shellIntegration.onStatusChange = newValue }
    }

    var onShellCommand: (@MainActor (ShellCommand) -> Void)? {
        get { shellIntegration.onCommand }
        set { shellIntegration.onCommand = newValue }
    }

    /// Through the view's paste path: bracketed when the program set mode 2004; otherwise a text with a line break
    /// asks first (Q11), and one over `TerminalLimits.maxPasteBytes` is refused with a notice. Adds nothing.
    func insert(text: String) {
        gridView.paste(text: text)
    }

    /// Through the view's input exit, as a typed key: `onUserInput` fires and a scrolled-up view returns to the bottom.
    func press(_ key: TerminalSessionKey) {
        gridView.send(key.bytes)
    }

    /// The mode the view's paste reads (`TerminalGridView.paste(text:)`).
    var isBracketedPasteOn: Bool {
        gridView.engine.modes.bracketedPaste
    }

    /// The prompts the shell marked on the normal screen and in the scrollback, oldest first, in absolute line
    /// numbers; reflow and the scrollback cap keep them with their rows.
    func shellPromptRecords() -> [TerminalPromptRecord] {
        engine.shellPromptRecords()
    }
}
