@testable import CoreKit
import Foundation
import Testing

struct SearchSupportTests {
    private static let root = URL(fileURLWithPath: NSTemporaryDirectory()).appending(path: "Kite Root")

    @Test func relativePathInsideOutsideAndRoot() {
        let root = Self.root
        #expect(ProjectPathRules.relativePath(of: root, root: root) == "")
        #expect(ProjectPathRules.relativePath(of: root.appending(path: "a/b c"), root: root) == "a/b c")
        #expect(ProjectPathRules.relativePath(of: root.appending(path: "a/", directoryHint: .isDirectory), root: root)
            == "a")
        #expect(ProjectPathRules.relativePath(of: URL(fileURLWithPath: root.path + "2/x"), root: root) == nil)
        #expect(ProjectPathRules.relativePath(of: root.deletingLastPathComponent(), root: root) == nil)
    }

    @Test func hiddenAndGitDirectoryComponents() {
        #expect(ProjectPathRules.isHidden(".env"))
        #expect(ProjectPathRules.isHidden("a/.config/b"))
        #expect(!ProjectPathRules.isHidden("a/b.c"))
        #expect(ProjectPathRules.isInGitDirectory("sub/.git/HEAD"))
        #expect(!ProjectPathRules.isInGitDirectory(".gitignore"))
    }

    @Test func collectorStopsAfterLimitAndMarksTruncation() {
        var collector = ContentMatchCollector(limit: 2)
        let match = ContentSearchMatch(relativePath: "a", line: 1, column: 1, lineText: "x", matchRanges: [0 ..< 1])
        let first = collector.append(match)
        let second = collector.append(match)
        #expect(first && second && !collector.isTruncated)
        let third = collector.append(match)
        #expect(!third)
        #expect(collector.result == ContentSearchResult(matches: [match, match], isTruncated: true))
    }

    @Test func collectorReportsFilesThatReachThePerFileLimit() {
        func match(_ path: String, _ line: Int) -> ContentSearchMatch {
            ContentSearchMatch(relativePath: path, line: line, column: 1, lineText: "x", matchRanges: [0 ..< 1])
        }
        var collector = ContentMatchCollector(limit: 10, perFileLimit: 2)
        for next in [match("a", 1), match("a", 2), match("b", 1), match("c", 1), match("c", 4)] {
            _ = collector.append(next)
        }
        #expect(collector.result.cappedFiles == ["a", "c"])
        var unlimited = ContentMatchCollector(limit: 10)
        _ = unlimited.append(match("a", 1))
        _ = unlimited.append(match("a", 2))
        #expect(unlimited.result.cappedFiles.isEmpty)
    }

    private func languageBundle(_ language: String) throws -> Bundle {
        let path = try #require(Bundle.module.path(forResource: language, ofType: "lproj"))
        return try #require(Bundle(path: path))
    }

    @Test func searchErrorMessagesInEnglishAndVietnamese() throws {
        let english = try languageBundle("en")
        let vietnamese = try languageBundle("vi")
        #expect(SearchError.invalidPattern.localizedMessage(bundle: english) == "The regular expression is not valid.")
        #expect(SearchError.invalidPattern.localizedMessage(bundle: vietnamese) == "Biểu thức chính quy không hợp lệ.")
        #expect(SearchError.cancelled.localizedMessage(bundle: english) == "The search was cancelled.")
        #expect(SearchError.cancelled.localizedMessage(bundle: vietnamese) == "Đã huỷ tìm kiếm.")
    }

    @Test func wrappedErrorsUseTheirOwnMessage() {
        let git = GitError.notARepository
        #expect(SearchError.git(git).errorDescription == git.errorDescription)
        let fileSystem = FileSystemError.notFound(Self.root)
        #expect(SearchError.fileSystem(fileSystem).errorDescription == fileSystem.errorDescription)
    }
}
