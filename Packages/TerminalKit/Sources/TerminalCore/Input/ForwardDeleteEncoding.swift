import Foundation

/// What the unmodified forward Delete key sends.
public enum ForwardDeleteEncoding: Sendable, CaseIterable {
    /// `CSI 3 ~`.
    case vt220
    /// DEL, 0x7F.
    case delete
}
