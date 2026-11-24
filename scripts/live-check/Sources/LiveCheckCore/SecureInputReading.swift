import Foundation

/// Secure Event Input as the harness process reads it: `IsSecureEventInputEnabled()` (system wide: true while any
/// process holds it) and the session dictionary's `kCGSSessionSecureInputPID` (which process holds it; 0 or absent:
/// none). Pure decisions for L2.sec.prompt.
public struct SecureInputReading: Sendable, Equatable {
    public static let pidKey = "kCGSSessionSecureInputPID"

    public let isEnabled: Bool
    public let holderPID: Int32?

    public init(isEnabled: Bool, holderPID: Int32?) {
        self.isEnabled = isEnabled
        self.holderPID = holderPID
    }

    /// `holderPID` from `CGSessionCopyCurrentDictionary`; 0 or a missing key mean nobody.
    public init(isEnabled: Bool, dictionary: [String: Any]?) {
        let number = (dictionary?[Self.pidKey] as? NSNumber)?.int32Value
        self.init(isEnabled: isEnabled, holderPID: number.flatMap { $0 > 0 ? $0 : nil })
    }

    /// On, and held by `pid` (when the session names a holder; with no holder named the system-wide flag decides).
    public func isHeld(by pid: Int32) -> Bool {
        isEnabled && (holderPID == nil || holderPID == pid)
    }

    /// Held by another process: the copy's part cannot be told apart.
    public func isHeldByOther(than pid: Int32) -> Bool {
        isEnabled && holderPID.map { $0 != pid } ?? isEnabled
    }

    public var summary: String {
        "IsSecureEventInputEnabled \(isEnabled), \(Self.pidKey) \(holderPID.map(String.init) ?? "none")"
    }
}
