import Foundation

/// Locale-aware number text for counts shown in the UI ("1,234" in English, "1.234" in Vietnamese).
enum CountFormatting {
    static func text(_ count: Int, locale: Locale = .current) -> String {
        count.formatted(.number.locale(locale))
    }
}
