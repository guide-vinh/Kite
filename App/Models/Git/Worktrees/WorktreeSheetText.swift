import Foundation

/// The texts of New AI Session in New Worktree…'s name sheet (G5), from the `Terminal` string table. Pure; `bundle`
/// selects the language (a `.lproj` in tests).
enum WorktreeSheetText {
    private static let table = "Terminal"

    static func title(bundle: Bundle = .main, locale: Locale = .current) -> String {
        String(localized: "terminal.worktree.sheet.title", table: table, bundle: bundle, locale: locale)
    }

    static func fieldLabel(bundle: Bundle = .main, locale: Locale = .current) -> String {
        String(localized: "terminal.worktree.sheet.field", table: table, bundle: bundle, locale: locale)
    }

    /// "Folder: <path>" (the path middle-truncated by the view).
    static func folderLabel(bundle: Bundle = .main, locale: Locale = .current) -> String {
        String(localized: "terminal.worktree.sheet.folder", table: table, bundle: bundle, locale: locale)
    }

    /// "From <branch>" or "From the detached commit <short id>".
    static func origin(_ origin: WorktreeOrigin, bundle: Bundle = .main, locale: Locale = .current) -> String {
        switch origin {
        case let .branch(name):
            String(
                localized: "terminal.worktree.sheet.fromBranch", defaultValue: "From \(name)",
                table: table, bundle: bundle, locale: locale
            )
        case let .detached(shortID):
            String(
                localized: "terminal.worktree.sheet.fromDetached", defaultValue: "From the detached commit \(shortID)",
                table: table, bundle: bundle, locale: locale
            )
        }
    }

    static func create(bundle: Bundle = .main, locale: Locale = .current) -> String {
        String(localized: "terminal.worktree.sheet.create", table: table, bundle: bundle, locale: locale)
    }

    static func cancel(bundle: Bundle = .main, locale: Locale = .current) -> String {
        String(localized: "terminal.worktree.sheet.cancel", table: table, bundle: bundle, locale: locale)
    }

    /// The progress line while git adds the worktree.
    static func creating(bundle: Bundle = .main, locale: Locale = .current) -> String {
        String(localized: "terminal.worktree.sheet.creating", table: table, bundle: bundle, locale: locale)
    }

    /// The accessibility label of the warning glyph by a name problem or git's failure (colour never says it alone).
    static func problem(bundle: Bundle = .main, locale: Locale = .current) -> String {
        String(localized: "terminal.worktree.sheet.problem", table: table, bundle: bundle, locale: locale)
    }
}
