import Carbon.HIToolbox
import CoreKit
import os

/// The real Secure Event Input (FR-TERM-88): Carbon's `EnableSecureEventInput` / `DisableSecureEventInput`. A failed
/// call is logged with its status only; nothing else is ever logged.
@MainActor
public final class SystemSecureEventInput: SecureEventInputControlling {
    private let logger: Logger

    public init(logger: Logger) {
        self.logger = logger
    }

    public func enable() {
        let status = EnableSecureEventInput()
        if status != noErr {
            logger.error("EnableSecureEventInput failed (status \(status, privacy: .public))")
        }
    }

    public func disable() {
        let status = DisableSecureEventInput()
        if status != noErr {
            logger.error("DisableSecureEventInput failed (status \(status, privacy: .public))")
        }
    }

    public var isEnabled: Bool {
        IsSecureEventInputEnabled()
    }
}
