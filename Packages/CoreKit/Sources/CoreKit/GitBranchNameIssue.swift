import Foundation

/// Why a name cannot be used for a new branch with its own worktree. The format cases follow
/// `git check-ref-format --branch`; `reservedName` also covers `@`, which git accepts but reads as HEAD.
public enum GitBranchNameIssue: Sendable, Equatable, Hashable {
    case empty
    /// Git would read the name as an option.
    case startsWithDash
    /// `HEAD` or `@`.
    case reservedName
    /// A control character, a space or one of `~` `^` `:` `?` `*` `[` `\`.
    case forbiddenCharacter
    case doubleDot
    /// The sequence `@{`.
    case atBrace
    /// A leading or trailing `/`, or `//`.
    case emptyComponent
    /// A part between slashes starts with `.`.
    case componentStartsWithDot
    /// A part between slashes ends with `.lock`.
    case componentEndsWithLock
    case endsWithDot
    /// A branch with this name exists (compared case-insensitively, as the macOS file system stores refs).
    /// `existing` is that branch's name as git has it.
    case branchExists(existing: String)
    /// A branch exists whose name is a folder of this one or has this one as a folder (`a` and `a/b`).
    case branchPathConflict(existing: String)
    /// The worktree folder for this name exists already (compared case-insensitively). `name`: the folder name.
    case folderExists(name: String)

    /// The readable message (English or Vietnamese, from the String Catalog).
    public var message: String {
        localizedMessage(bundle: .module)
    }

    /// The message in `locale`'s language, for a view that passes its `\.locale`.
    public func message(locale: Locale) -> String {
        localizedMessage(bundle: CoreKitLanguageBundle.bundle(for: locale))
    }

    /// The message looked up in `bundle`; tests pass a single-language `.lproj` bundle.
    func localizedMessage(bundle: Bundle) -> String {
        switch self {
        case .empty:
            String(localized: "git.branchName.empty", table: "GitErrors", bundle: bundle)
        case .startsWithDash:
            String(localized: "git.branchName.startsWithDash", table: "GitErrors", bundle: bundle)
        case .reservedName:
            String(localized: "git.branchName.reservedName", table: "GitErrors", bundle: bundle)
        case .forbiddenCharacter:
            String(localized: "git.branchName.forbiddenCharacter", table: "GitErrors", bundle: bundle)
        case .doubleDot:
            String(localized: "git.branchName.doubleDot", table: "GitErrors", bundle: bundle)
        case .atBrace:
            String(localized: "git.branchName.atBrace", table: "GitErrors", bundle: bundle)
        default:
            structureMessage(bundle: bundle)
        }
    }

    private func structureMessage(bundle: Bundle) -> String {
        switch self {
        case .emptyComponent:
            String(localized: "git.branchName.emptyComponent", table: "GitErrors", bundle: bundle)
        case .componentStartsWithDot:
            String(localized: "git.branchName.componentStartsWithDot", table: "GitErrors", bundle: bundle)
        case .componentEndsWithLock:
            String(localized: "git.branchName.componentEndsWithLock", table: "GitErrors", bundle: bundle)
        case .endsWithDot:
            String(localized: "git.branchName.endsWithDot", table: "GitErrors", bundle: bundle)
        case let .branchExists(existing):
            String(localized: "git.branchName.branchExists \(existing)", table: "GitErrors", bundle: bundle)
        case let .branchPathConflict(existing):
            String(localized: "git.branchName.branchPathConflict \(existing)", table: "GitErrors", bundle: bundle)
        case let .folderExists(name):
            String(localized: "git.branchName.folderExists \(name)", table: "GitErrors", bundle: bundle)
        case .empty, .startsWithDash, .reservedName, .forbiddenCharacter, .doubleDot, .atBrace:
            // Unreachable: `localizedMessage(bundle:)` handles these first. Reuse a message rather than trapping.
            String(localized: "git.branchName.empty", table: "GitErrors", bundle: bundle)
        }
    }
}
