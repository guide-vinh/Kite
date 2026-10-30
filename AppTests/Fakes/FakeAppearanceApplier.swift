@testable import Kite

/// Records every appearance the settings model applies app-wide, in order.
@MainActor
final class FakeAppearanceApplier: AppAppearanceApplying {
    private(set) var applied: [AppearancePreference] = []

    func apply(_ preference: AppearancePreference) {
        applied.append(preference)
    }
}
