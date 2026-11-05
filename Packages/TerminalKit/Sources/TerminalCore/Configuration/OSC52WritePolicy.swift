import Foundation

/// Whether a program may write the clipboard with OSC 52 (ADR 0031 D9, TE-SEC-01). Reading the clipboard is never
/// possible and has no policy.
public enum OSC52WritePolicy: Sendable, Equatable {
    /// Writes are dropped (the default).
    case deny
    /// Writes reach the host (the opt-in, DECISIONS 2026-11-04 Q2).
    case allow
}
