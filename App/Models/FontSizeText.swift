import Foundation

/// A font size as Settings show it next to its stepper: at most `Limits.fontSizeFractionDigits` decimals, in the
/// user's locale (e.g. "12.5", "12,5", "13").
enum FontSizeText {
    static func text(_ size: Double, locale: Locale) -> String {
        let digits = 0 ... Limits.fontSizeFractionDigits
        return size.formatted(.number.precision(.fractionLength(digits)).locale(locale))
    }
}
