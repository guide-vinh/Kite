import CoreKit

public extension KiteTerminalSession {
    /// Whether the shell's terminal is at a secret prompt (`PTYSecretPrompt`, FR-TERM-88); `false` while not running.
    var isAtSecretPrompt: Bool {
        guard state == .running, let terminal else {
            return false
        }
        return terminal.isAtSecretPrompt
    }
}
