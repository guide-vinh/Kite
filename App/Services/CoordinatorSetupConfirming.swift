import Foundation

/// Asks before Kite writes the coordinator hub's template into a folder (step 52; `AlertCoordinatorSetupConfirmer`, a
/// fake in tests).
@MainActor
protocol CoordinatorSetupConfirming {
    /// `true` when the user agreed to set up `hub`.
    func confirmSetup(in hub: URL) async -> Bool
}
