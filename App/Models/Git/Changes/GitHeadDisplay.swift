import CoreKit
import Foundation

/// What the UI shows for HEAD. Keeps the parts apart so a view can style them (e.g. the detached hash in SF Mono).
enum GitHeadDisplay: Sendable, Equatable {
    /// On a branch with commits.
    case branch(name: String)
    /// Detached HEAD; `shortID` is the abbreviated commit id.
    case detached(shortID: String)
    /// On a branch with no commits yet.
    case unborn(name: String)
    /// Git reported no branch information.
    case unknown

    init(head: GitHead?) {
        switch head {
        case let .branch(name, _): self = .branch(name: name)
        case let .detached(oid): self = .detached(shortID: String(oid.prefix(Limits.shortObjectIDLength)))
        case let .unborn(name): self = .unborn(name: name)
        case nil: self = .unknown
        }
    }

    /// "main", "Detached at 1a2b3c4", "main — No commits yet" or "Unknown branch".
    func title(bundle: Bundle = .main, locale: Locale = .current) -> String {
        switch self {
        case let .branch(name):
            name
        case let .detached(shortID):
            String(
                localized: "git.head.detached",
                defaultValue: "Detached at \(shortID)",
                table: "Workspace",
                bundle: bundle,
                locale: locale
            )
        case let .unborn(name):
            String(
                localized: "git.head.unborn",
                defaultValue: "\(name) — No commits yet",
                table: "Workspace",
                bundle: bundle,
                locale: locale
            )
        case .unknown:
            String(localized: "git.head.unknown", table: "Workspace", bundle: bundle, locale: locale)
        }
    }
}
