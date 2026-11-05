import Foundation

/// The find bar's strings (`Resources/Localizable.xcstrings`, English + Vietnamese; brief T12 B3).
enum TerminalFindStrings {
    /// Every key of the catalog this type uses (the localization test checks the catalog against all key lists).
    static let keys = [
        "terminal.find.field.placeholder", "terminal.find.field.label", "terminal.find.previous",
        "terminal.find.next", "terminal.find.caseSensitive", "terminal.find.close", "terminal.find.noResults",
        "terminal.find.position", "terminal.find.truncatedTotal",
    ]

    static var fieldPlaceholder: String {
        String(localized: "terminal.find.field.placeholder", defaultValue: "Find", bundle: .module)
    }

    static var fieldLabel: String {
        String(localized: "terminal.find.field.label", defaultValue: "Find in terminal", bundle: .module)
    }

    static var previous: String {
        String(localized: "terminal.find.previous", defaultValue: "Previous match", bundle: .module)
    }

    static var next: String {
        String(localized: "terminal.find.next", defaultValue: "Next match", bundle: .module)
    }

    static var caseSensitive: String {
        String(localized: "terminal.find.caseSensitive", defaultValue: "Match case", bundle: .module)
    }

    static var close: String {
        String(localized: "terminal.find.close", defaultValue: "Close find bar", bundle: .module)
    }

    static var noResults: String {
        String(localized: "terminal.find.noResults", defaultValue: "No results", bundle: .module)
    }

    /// "3 of 120"; "3 of 10,000+" when the search stopped at the cap. Numbers use `locale`'s grouping.
    static func position(current: Int, total: Int, isTruncated: Bool, locale: Locale = .current) -> String {
        let currentText = current.formatted(.number.locale(locale))
        var totalText = total.formatted(.number.locale(locale))
        if isTruncated {
            totalText = String(
                localized: "terminal.find.truncatedTotal", defaultValue: "\(totalText)+", bundle: .module
            )
        }
        return String(
            localized: "terminal.find.position",
            defaultValue: "\(currentText) of \(totalText)",
            bundle: .module
        )
    }
}
