/// The appearance applier of the app running under tests (`KITE_UNDER_TEST=1`): it never changes the test host's
/// global appearance, so hosted-window tests keep the appearance they set on their own windows.
struct InertAppearanceApplier: AppAppearanceApplying {
    func apply(_: AppearancePreference) {}
}
