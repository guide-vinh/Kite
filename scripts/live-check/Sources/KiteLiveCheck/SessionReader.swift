import CoreGraphics
import Foundation
import LiveCheckCore

/// Reads the login session's lock state (`CGSessionCopyCurrentDictionary`), read-only.
enum SessionReader {
    static func current() -> SessionLockState {
        SessionLockState(dictionary: CGSessionCopyCurrentDictionary() as? [String: Any])
    }
}
