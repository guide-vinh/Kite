/// How full a menu bar row's context is (step 52), which colours its bar: the accent below
/// `Limits.menuBarContextWarningFraction`, the sun's amber from it, the deleted-status red from
/// `Limits.menuBarContextCriticalFraction`. Asset colours with light and dark values; `MenuBarContextLevelTests` checks
/// the thresholds and that the warning and critical fills stand out from the panel (3:1, a graphic).
enum MenuBarContextLevel: Sendable, Equatable, CaseIterable {
    case normal
    case warning
    case critical

    /// `fraction` is the share of the window in use, 0…1.
    init(fraction: Double) {
        if fraction >= Limits.menuBarContextCriticalFraction {
            self = .critical
        } else if fraction >= Limits.menuBarContextWarningFraction {
            self = .warning
        } else {
            self = .normal
        }
    }

    /// The bar's fill.
    var fill: ColorAssetName {
        switch self {
        case .normal: .accentColor
        case .warning: .sunText
        case .critical: .statusDeletedText
        }
    }
}
