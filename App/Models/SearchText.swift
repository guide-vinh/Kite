import Foundation

/// The formatted texts of Quick Open and Find in Files (`Search` string table), with counts formatted for the locale.
/// `bundle` selects the table (a language's `.lproj` in tests).
enum SearchText {
    private static let table = "Search"

    /// "Showing first 2,000 results" above a truncated result list.
    static func truncatedNotice(limit: Int, bundle: Bundle = .main, locale: Locale = .current) -> String {
        let count = CountFormatting.text(limit, locale: locale)
        return String(
            localized: "find.truncated", defaultValue: "Showing first \(count) results",
            table: table, bundle: bundle, locale: locale
        )
    }

    /// "First 100 matches in this file" under a file that reached the searcher's per-file cap.
    static func cappedFileNotice(count: Int, bundle: Bundle = .main, locale: Locale = .current) -> String {
        let formatted = CountFormatting.text(count, locale: locale)
        return String(
            localized: "find.fileCapped", defaultValue: "First \(formatted) matches in this file",
            table: table, bundle: bundle, locale: locale
        )
    }

    /// Search Everywhere's hand-off row: "Find in Files: viewModel".
    static func findInFilesRow(query: String, bundle: Bundle = .main, locale: Locale = .current) -> String {
        String(
            localized: "searchEverywhere.findInFiles", defaultValue: "Find in Files: \(query)",
            table: table, bundle: bundle, locale: locale
        )
    }

    /// The Find in Files popup's summary: "Matches: 12 · Files: 3".
    static func popupSummary(
        matches: Int, files: Int, bundle: Bundle = .main, locale: Locale = .current
    ) -> String {
        let matchCount = CountFormatting.text(matches, locale: locale)
        let fileCount = CountFormatting.text(files, locale: locale)
        return String(
            localized: "findPopup.summary", defaultValue: "Matches: \(matchCount) · Files: \(fileCount)",
            table: table, bundle: bundle, locale: locale
        )
    }

    /// The Find in Files preview's header: "Line 12" (a line number: no grouping separators).
    static func previewLine(_ line: Int, bundle: Bundle = .main, locale: Locale = .current) -> String {
        let number = String(line)
        return String(
            localized: "findPopup.preview.line", defaultValue: "Line \(number)",
            table: table, bundle: bundle, locale: locale
        )
    }

    /// Tooltip of the regex toggle: its name, then that a case-insensitive regex is ASCII-only inside a repository
    /// (`git grep` runs under `LC_ALL=C`; FR-SEARCH-05).
    static func regexOptionHelp(bundle: Bundle = .main, locale: Locale = .current) -> String {
        String(
            localized: "find.option.regex.help",
            defaultValue: """
            Use Regular Expression. Inside a git repository, a regular expression ignores case for ASCII letters only \
            (Match Case off).
            """,
            table: table, bundle: bundle, locale: locale
        )
    }

    /// Quick Open when the project's file list could not be built: "Couldn't list the project's files. <reason> …".
    static func quickOpenIndexFailed(reason: String, bundle: Bundle = .main, locale: Locale = .current) -> String {
        String(
            localized: "quickOpen.indexFailed",
            defaultValue: "Couldn't list the project's files. \(reason) Open Quick Open again to retry.",
            table: table, bundle: bundle, locale: locale
        )
    }

    /// VoiceOver label of a result line: "Line 12: let x = 1".
    static func lineLabel(line: Int, text: String, bundle: Bundle = .main, locale: Locale = .current) -> String {
        let number = String(line) // A line number, not a count: no grouping separators.
        return String(
            localized: "find.row.label", defaultValue: "Line \(number): \(text)",
            table: table, bundle: bundle, locale: locale
        )
    }

    /// VoiceOver label of a file header: "Sources/a.swift, matches: 3".
    static func fileLabel(path: String, count: Int, bundle: Bundle = .main, locale: Locale = .current) -> String {
        let formatted = CountFormatting.text(count, locale: locale)
        return String(
            localized: "find.file.label", defaultValue: "\(path), matches: \(formatted)",
            table: table, bundle: bundle, locale: locale
        )
    }

    /// VoiceOver label of a Quick Open row: "a.swift, in Sources", "Sources, folder, in Packages/CoreKit"; at the
    /// root just the name ("README.md") or "<name>, folder".
    static func quickOpenRowLabel(_ row: QuickOpenRow, bundle: Bundle = .main, locale: Locale = .current) -> String {
        let name = row.name
        let folder = row.folder
        switch (row.isDirectory, folder.isEmpty) {
        case (false, true):
            return name
        case (false, false):
            return String(
                localized: "quickOpen.row.file", defaultValue: "\(name), in \(folder)",
                table: table, bundle: bundle, locale: locale
            )
        case (true, true):
            return String(
                localized: "quickOpen.row.rootFolder", defaultValue: "\(name), folder",
                table: table, bundle: bundle, locale: locale
            )
        case (true, false):
            return String(
                localized: "quickOpen.row.folder", defaultValue: "\(name), folder, in \(folder)",
                table: table, bundle: bundle, locale: locale
            )
        }
    }
}
