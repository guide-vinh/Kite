import Foundation

/// Why a typed name cannot be a new branch (`BranchNameValidator`), with the four messages of git spec §2.
enum BranchNameProblem: Sendable, Equatable {
    /// A local branch has this name.
    case exists(name: String)
    /// A ref stands in the way: `a` when `a/b` exists, or `a/b` when `a` exists. `ref` is that branch.
    case refDirectory(name: String, ref: String)
    /// `git check-ref-format` refuses it.
    case invalid
    /// It starts or ends with "/".
    case slash

    func message(bundle: Bundle = .main, locale: Locale = .current) -> String {
        switch self {
        case let .exists(name):
            String(
                localized: "git.branch.error.exists", defaultValue: "“\(name)” already exists.",
                table: "Git", bundle: bundle, locale: locale
            )
        case let .refDirectory(name, ref):
            String(
                localized: "git.branch.error.refDirectory",
                defaultValue: "“\(name)” already exists as a directory of refs (\(ref)). Use another name.",
                table: "Git", bundle: bundle, locale: locale
            )
        case .invalid:
            String(localized: "git.branch.error.invalid", table: "Git", bundle: bundle, locale: locale)
        case .slash:
            String(localized: "git.branch.error.slash", table: "Git", bundle: bundle, locale: locale)
        }
    }
}
