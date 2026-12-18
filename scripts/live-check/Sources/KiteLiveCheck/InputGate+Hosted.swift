import CoreGraphics

extension InputGate {
    /// BASICS2, hosted runner only. No focus guard.
    func postHosted(_ event: CGEvent) throws {
        try HostedHand(gate: self).requireHosted(); event.post(tap: .cghidEventTap)
    }
}
