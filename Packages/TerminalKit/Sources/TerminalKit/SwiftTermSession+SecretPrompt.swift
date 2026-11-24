import CoreKit

public extension SwiftTermSession {
    /// Whether the shell's terminal is at a secret prompt (`PTYSecretPrompt`, FR-TERM-88): read from SwiftTerm's PTY
    /// master on the main actor, where `terminate()` closes it, so the descriptor is never a closed one.
    var isAtSecretPrompt: Bool {
        guard isShellRunning, let master = terminalView.process?.childfd, master >= 0 else {
            return false
        }
        return PTYSecretPrompt.read(descriptor: master)
    }
}
