import Foundation

/// The login session as `CGSessionCopyCurrentDictionary` describes it: whether the screen is locked
/// (`CGSSessionScreenIsLocked`) and whether the session is on the console (`kCGSSessionOnConsoleKey`). A live run needs
/// an unlocked console session: with the screen locked the frontmost app is the login window, so no check can run.
/// No dictionary at all (no window server session) is not usable either.
public struct SessionLockState: Sendable, Equatable {
    public static let screenLockedKey = "CGSSessionScreenIsLocked"
    /// The value of `kCGSessionOnConsoleKey`.
    public static let onConsoleKey = "kCGSSessionOnConsoleKey"
    /// The refusal (preflight, exit 3) and the abort reason (mid-run, exit 2).
    public static let lockedReason = "screen locked: live run needs an unlocked session"

    public let hasSession: Bool
    public let isScreenLocked: Bool
    public let isOnConsole: Bool

    public init(hasSession: Bool, isScreenLocked: Bool, isOnConsole: Bool) {
        self.hasSession = hasSession
        self.isScreenLocked = isScreenLocked
        self.isOnConsole = isOnConsole
    }

    /// `nil` = no session dictionary. A missing lock key means not locked; a missing console key means not on console.
    public init(dictionary: [String: Any]?) {
        guard let dictionary else {
            self.init(hasSession: false, isScreenLocked: false, isOnConsole: false)
            return
        }
        self.init(
            hasSession: true,
            isScreenLocked: Self.flag(dictionary[Self.screenLockedKey]),
            isOnConsole: Self.flag(dictionary[Self.onConsoleKey])
        )
    }

    public var isUsable: Bool {
        hasSession && !isScreenLocked && isOnConsole
    }

    /// What was read, for the log and the refusal.
    public var summary: String {
        guard hasSession else { return "no session dictionary" }
        return "screen locked: \(isScreenLocked), on console: \(isOnConsole)"
    }

    static func flag(_ value: Any?) -> Bool {
        if let bool = value as? Bool {
            return bool
        }
        return (value as? NSNumber)?.boolValue ?? false
    }
}
