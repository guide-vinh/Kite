import CoreKit
@testable import Kite

/// Counts Secure Event Input calls the way the system does (FR-TERM-88), and records every call, so a test sees
/// whether they stayed balanced. Never calls the system.
@MainActor
final class FakeSecureEventInput: SecureEventInputControlling {
    enum Call: Equatable {
        case enable
        case disable
    }

    private(set) var calls: [Call] = []
    /// The system's counter: +1 per `enable()`, -1 per `disable()`.
    private(set) var count = 0
    /// The lowest and highest `count` seen; a balanced owner keeps it within 0…1.
    private(set) var lowest = 0
    private(set) var highest = 0

    func enable() {
        calls.append(.enable)
        count += 1
        highest = max(highest, count)
    }

    func disable() {
        calls.append(.disable)
        count -= 1
        lowest = min(lowest, count)
    }

    var isEnabled: Bool {
        count > 0
    }
}
