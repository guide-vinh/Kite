/// Applies the app-wide light/dark appearance the user chose. The composition root injects the real applier
/// (`AppKitAppearanceApplier`) or, under tests, one that leaves the test host's appearance alone.
@MainActor
protocol AppAppearanceApplying {
    func apply(_ preference: AppearancePreference)
}
