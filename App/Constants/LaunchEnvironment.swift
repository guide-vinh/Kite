/// Process environment variables the app reads at launch.
enum LaunchEnvironment {
    /// Set to `enabledValue` by the `Kite` scheme's test action: the hosted app then uses in-memory
    /// settings (nothing touches disk) and does not restore the last project.
    static let underTestKey = "KITE_UNDER_TEST"
    /// The value of `underTestKey` that turns test isolation on.
    static let enabledValue = "1"
}
