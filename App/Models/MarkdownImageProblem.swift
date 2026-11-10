import Foundation

/// Why the Markdown preview does not show an image: its alt text shows with the "image not loaded" mark, and this
/// reason as the mark's help text.
enum MarkdownImageProblem: Error, Equatable, Sendable {
    /// `http`, `https`, `data:` or any other scheme: never loaded (no network).
    case remote
    /// A local path that resolves outside the project folder (also through a symbolic link).
    case outsideProject
    /// Missing, not an image, or unreadable.
    case unreadable
    /// Over `Limits.markdownImages`.
    case tooLarge

    func message(bundle: Bundle = .main, locale: Locale = .current) -> String {
        switch self {
        case .remote:
            String(localized: "preview.markdown.image.remote", table: "Preview", bundle: bundle, locale: locale)
        case .outsideProject:
            String(localized: "preview.markdown.image.outsideProject", table: "Preview", bundle: bundle, locale: locale)
        case .unreadable:
            String(localized: "preview.markdown.image.unreadable", table: "Preview", bundle: bundle, locale: locale)
        case .tooLarge:
            String(localized: "preview.markdown.image.tooLarge", table: "Preview", bundle: bundle, locale: locale)
        }
    }
}
