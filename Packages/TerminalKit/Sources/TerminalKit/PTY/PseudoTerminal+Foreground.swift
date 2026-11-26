import Darwin
import TerminalCore

extension PseudoTerminal {
    /// Who has the terminal's foreground now (G7): the shell's own group, another group, or `.unknown` once the session
    /// ended or the group cannot be read. One `tcgetpgrp` on the master, which never blocks, read under the lock that
    /// guards closing it (like `isAtSecretPrompt`), so an agent turn is judged by the state before the key's bytes are
    /// written.
    var foregroundOwner: TerminalAgentTurnRule.Foreground {
        guard isRunning else {
            return .unknown
        }
        let shell = pid
        do {
            return try master.withOpenDescriptor { descriptor in
                let group = tcgetpgrp(descriptor)
                guard group > 0 else {
                    return TerminalAgentTurnRule.Foreground.unknown
                }
                return group == shell ? .shell : .program
            } ?? .unknown
        } catch {
            return .unknown // Unreachable: the body never throws, and `withOpenDescriptor` only throws the body's error.
        }
    }
}
