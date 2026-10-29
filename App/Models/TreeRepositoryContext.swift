import CoreKit
import Foundation

/// What the file tree needs to apply `.gitignore`: the repository root (from git status) and the checker.
struct TreeRepositoryContext: Sendable {
    let root: URL
    let ignoreChecker: any IgnoreChecking
}
