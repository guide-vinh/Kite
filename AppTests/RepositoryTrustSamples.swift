import CoreKit
import Foundation
@testable import Kite

/// Reports and requests of the trust step's tests and renders (GITTRUST). Invented paths only.
enum RepositoryTrustSamples {
    static let repositoryID = "/home/sample/Projects/Lantern/.git"
    static let home = URL(filePath: "/home/sample", directoryHint: .isDirectory)
    static let project = URL(filePath: "/home/sample/Projects/Lantern", directoryHint: .isDirectory)

    static let hooksOnly = RepositoryCodeReport(repositoryID: repositoryID, items: [
        RepositoryCodeItem(kind: .hooksPath, name: "core.hookspath", value: ".githooks"),
        RepositoryCodeItem(kind: .hook, name: "post-checkout"),
        RepositoryCodeItem(kind: .hook, name: "pre-commit"),
    ])

    /// A hook for every action (each one writes the index).
    static let everyAction = RepositoryCodeReport(repositoryID: repositoryID, items: [
        RepositoryCodeItem(kind: .hook, name: "post-index-change"),
        RepositoryCodeItem(kind: .hook, name: "pre-commit"),
    ])

    static let mixed = RepositoryCodeReport(repositoryID: repositoryID, items: [
        RepositoryCodeItem(kind: .hook, name: "pre-commit"),
        RepositoryCodeItem(kind: .command, name: "gpg.program", value: "/home/sample/.local/bin/sign-commits"),
        RepositoryCodeItem(
            kind: .command,
            name: "filter.vault.clean",
            value: "sh /home/sample/tools/vault.sh --encrypt"
        ),
        RepositoryCodeItem(kind: .command, name: "merge.lockfile.driver", value: "lockmerge %O %A %B"),
    ])

    static let empty = RepositoryCodeReport(repositoryID: repositoryID, items: [])

    static func request(
        _ report: RepositoryCodeReport,
        action: RepositoryTrustAction = .commit
    ) -> RepositoryTrustRequest {
        RepositoryTrustRequest(action: action, report: report, origin: project)
    }
}
