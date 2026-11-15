import Foundation

/// The formatted texts of the editor's cards (`Editor` string table), with counts formatted for the locale. `bundle`
/// selects the table (a language's `.lproj` in tests).
enum EditorText {
    private static let table = "Editor"

    /// "Lines 1 to 1,250" under the Go to Line field.
    static func goToLineRange(lineCount: Int, bundle: Bundle = .main, locale: Locale = .current) -> String {
        let count = CountFormatting.text(lineCount, locale: locale)
        return String(
            localized: "editor.goToLine.range", defaultValue: "Lines 1 to \(count)",
            table: table, bundle: bundle, locale: locale
        )
    }

    /// "Line 42 is past the end. Return goes to the last line, 34." under the Go to Line field (UX2-55).
    static func goToLinePastEnd(
        line: Int, lineCount: Int, bundle: Bundle = .main, locale: Locale = .current
    ) -> String {
        let target = CountFormatting.text(line, locale: locale)
        let last = CountFormatting.text(lineCount, locale: locale)
        return String(
            localized: "editor.goToLine.pastEnd",
            defaultValue: "Line \(target) is past the end. Return goes to the last line, \(last).",
            table: table, bundle: bundle, locale: locale
        )
    }
}
