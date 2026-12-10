import CoreKit

/// Secure Event Input that never calls the system (FR-TERM-88): the composition root's choice under tests and
/// renders, so no test run turns secure input on for the machine.
@MainActor
final class InertSecureEventInput: SecureEventInputControlling {
    private(set) var count = 0

    func enable() {
        count += 1
    }

    func disable() {
        count -= 1
    }

    var isEnabled: Bool {
        count > 0
    }
}
