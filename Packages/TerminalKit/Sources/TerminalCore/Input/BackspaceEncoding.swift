import Foundation

/// What the Backspace key sends.
public enum BackspaceEncoding: Sendable, CaseIterable {
    /// DEL, 0x7F.
    case delete
    /// BS, 0x08.
    case backspace
}
