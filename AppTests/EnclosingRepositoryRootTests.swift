import Foundation
@testable import Kite
import Testing

/// The git working tree a file from the system belongs to (ADR 2026-12-04-document-types): the nearest folder with a
/// `.git` entry, from the file's folder up to `/`.
struct EnclosingRepositoryRootTests {
    private func folder(_ path: String) -> URL {
        URL(filePath: path, directoryHint: .isDirectory)
    }

    private func root(of path: String, repositories: [String]) -> String? {
        let keys = Set(repositories.map { DirectoryKey(folder($0)) })
        return EnclosingRepositoryRoot.root(of: folder(path)) { keys.contains(DirectoryKey($0)) }
            .map { DirectoryKey($0).path }
    }

    @Test func theFoldersOwnRepository() {
        #expect(root(of: "/Developer/harbor", repositories: ["/Developer/harbor"]) == "/Developer/harbor")
    }

    @Test func aRepositoryAboveTheFolder() {
        #expect(root(of: "/Developer/harbor/Sources/App", repositories: ["/Developer/harbor"]) == "/Developer/harbor")
    }

    /// A submodule or nested repository inside another: the nearest one wins.
    @Test func theNearestRepositoryWins() {
        let repositories = ["/Developer/harbor", "/Developer/harbor/Vendor/kit"]
        #expect(root(of: "/Developer/harbor/Vendor/kit/Sources", repositories: repositories) ==
            "/Developer/harbor/Vendor/kit")
    }

    @Test func noRepositoryUpToTheRoot() {
        #expect(root(of: "/Elsewhere/notes", repositories: ["/Developer/harbor"]) == nil)
    }

    @Test func theRootItselfIsChecked() {
        #expect(root(of: "/Elsewhere", repositories: ["/"]) == "/")
        #expect(root(of: "/", repositories: []) == nil)
    }

    @Test func aNameWithSpacesAndUnicode() {
        let repo = "/Developer/dự án mới"
        #expect(root(of: "\(repo)/tài liệu", repositories: [repo]) == repo)
    }
}
