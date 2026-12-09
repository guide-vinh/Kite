import Foundation

/// Where a handoff file goes in the hub (G9): `handoffs/<UTC time>-<project slug>[-n].md`, for example
/// `handoffs/20261125T103102Z-harbor.md`. The time first, so the names sort by when they were written; the slug is
/// plain ASCII (`a-z`, `0-9`, `-`), so the name needs no quoting anywhere. Pure (`HubHandoffFileNameTests`).
enum HubHandoffFileName {
    /// The hub's subfolder for handoff files. A folder name, not UI text, so never localized.
    static let folderName = "handoffs"
    static let fileExtension = "md"
    /// The slug of a project whose name leaves no ASCII letter or digit.
    static let fallbackSlug = "session"
    private static let separator: Character = "-"

    /// The handoff folder of `hub`.
    static func folder(in hub: URL) -> URL {
        hub.appending(path: folderName, directoryHint: .isDirectory)
    }

    /// The name for `attempt` (1 is the plain name, 2 adds `-2` …).
    static func name(created: Date, project: String, attempt: Int) -> String {
        let suffix = attempt > 1 ? "\(separator)\(attempt)" : ""
        return "\(timestamp(created))\(separator)\(slug(project))\(suffix).\(fileExtension)"
    }

    /// `yyyyMMdd'T'HHmmss'Z'` in UTC, on the Gregorian calendar whatever the user's settings.
    static func timestamp(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: posixLocale)
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.timeZone = .gmt
        formatter.dateFormat = timestampFormat
        return formatter.string(from: date)
    }

    private static let posixLocale = "en_US_POSIX"
    private static let timestampFormat = "yyyyMMdd'T'HHmmss'Z'"

    /// Lower-case ASCII letters and digits; accents dropped (`đ` as `d`); every other run becomes one `-`; no `-` at
    /// either end; at most `Limits.hubHandoffSlugLength` characters; `fallbackSlug` when nothing is left.
    static func slug(_ project: String) -> String {
        let folded = project.replacingOccurrences(of: "đ", with: "d").replacingOccurrences(of: "Đ", with: "D")
            .folding(options: [.diacriticInsensitive, .caseInsensitive], locale: Locale(identifier: posixLocale))
        var slug = ""
        for scalar in folded.unicodeScalars {
            if scalar.isASCII, CharacterSet.alphanumerics.contains(scalar) {
                slug.unicodeScalars.append(scalar)
            } else if slug.last != separator {
                slug.append(separator)
            }
        }
        let trimmed = String(slug.trimmingCharacters(in: CharacterSet(charactersIn: String(separator)))
            .prefix(Limits.hubHandoffSlugLength))
        let clean = trimmed.hasSuffix(String(separator)) ? String(trimmed.dropLast()) : trimmed
        return clean.isEmpty ? fallbackSlug : clean.lowercased()
    }
}
