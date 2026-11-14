import Foundation

/// One shell integration mark (FR-TERM-19, brief 49 Peer 1): what the shell said happened, decoded from an OSC 133
/// or OSC 633 payload by `ShellIntegrationDecoder`.
public enum ShellIntegrationMark: Sendable, Equatable {
    /// `A`: a prompt is about to be drawn (sent from zsh's `precmd`).
    case promptStart
    /// `C`: the command line was accepted and the command starts now (sent from `preexec`).
    case commandStart
    /// `D[;<exit>]`: the command ended with `exit` (`nil` when the mark carries none).
    case commandFinished(exit: Int32?)
    /// `633;E;<command>;<nonce>`: the command line exactly as typed, unescaped; only with the session's nonce.
    case commandLine(String)
}
