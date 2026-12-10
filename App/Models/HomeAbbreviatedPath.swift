import Foundation

/// A path for display with the home directory shown as `~` (`<home>/Kite` → `~/Kite`). Pure: the home directory
/// is passed in, so tests never depend on the machine.
enum HomeAbbreviatedPath {
    private static let tilde = "~"
    private static let separator = "/"

    static func text(for path: String, home: String) -> String {
        let trimmedHome = home.hasSuffix(separator) && home.count > 1 ? String(home.dropLast()) : home
        guard !trimmedHome.isEmpty, trimmedHome != separator else {
            return path
        }
        if path == trimmedHome || path == trimmedHome + separator {
            return tilde
        }
        let prefix = trimmedHome + separator
        guard path.hasPrefix(prefix) else {
            return path // Not under home, including a sibling such as `<home>y` (shares the prefix).
        }
        return tilde + separator + path.dropFirst(prefix.count)
    }
}
