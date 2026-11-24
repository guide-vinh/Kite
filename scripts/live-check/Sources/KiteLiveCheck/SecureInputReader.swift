import Carbon
import CoreGraphics
import Foundation
import LiveCheckCore

/// Reads Secure Event Input from the harness process (L2.sec.prompt), read-only: `IsSecureEventInputEnabled()`
/// (HIToolbox, system wide) and the session's `kCGSSessionSecureInputPID` (`CGSessionCopyCurrentDictionary`), the
/// process that holds it.
enum SecureInputReader {
    static func current() -> SecureInputReading {
        SecureInputReading(
            isEnabled: IsSecureEventInputEnabled(),
            dictionary: CGSessionCopyCurrentDictionary() as? [String: Any]
        )
    }
}
