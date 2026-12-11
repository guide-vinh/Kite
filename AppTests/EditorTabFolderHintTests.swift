import Foundation
@testable import Kite
import Testing

/// `EditorTabFolderHint` (SMALLUX): only names shown by two or more files get a hint; the hint is the innermost
/// folder, or as many folders as it takes to tell the files apart.
struct EditorTabFolderHintTests {
    private func file(_ path: String) -> URL {
        URL(filePath: path, directoryHint: .notDirectory)
    }

    @Test func onlyRepeatedNamesGetTheirParentFolder() {
        let docs = file("/project/docs/dropped.txt")
        let other = file("/project/b3/dropped.txt")
        let unique = file("/project/docs/notes.txt")
        let hints = EditorTabFolderHint.hints(for: [docs, other, unique])
        #expect(hints == [docs: "docs", other: "b3"])
    }

    @Test func noRepeatedNamesNoHints() {
        #expect(EditorTabFolderHint.hints(for: [file("/project/a.txt"), file("/project/src/b.txt")]).isEmpty)
        #expect(EditorTabFolderHint.hints(for: []).isEmpty)
    }

    /// A file and its diff tab are one file: no hint.
    @Test func tabsOfOneFileCountOnce() {
        let readme = file("/project/README.md")
        #expect(EditorTabFolderHint.hints(for: [readme, readme]).isEmpty)
    }

    /// Different parents: one folder is enough, even when other files share a deeper folder.
    @Test func minimalDistinguishingParent() {
        let first = file("/project/a/src/x.swift")
        let second = file("/project/b/src/x.swift")
        let third = file("/project/c/lib/x.swift")
        let hints = EditorTabFolderHint.hints(for: [first, second, third])
        #expect(hints[third] == "lib")
        #expect(hints[first] == "a/src")
        #expect(hints[second] == "b/src")
    }

    @Test func nestedEqualParentsWalkUpUntilTheyDiffer() {
        let first = file("/project/app/one/Sources/main.swift")
        let second = file("/project/app/two/Sources/main.swift")
        #expect(EditorTabFolderHint.hints(for: [first, second]) == [
            first: "one/Sources", second: "two/Sources",
        ])
    }

    /// One file's folders are the innermost folders of the other's: the shorter path shows all of its own.
    @Test func oneParentChainInsideTheOther() {
        let short = file("/p/x.txt")
        let long = file("/q/p/x.txt")
        #expect(EditorTabFolderHint.hints(for: [short, long]) == [short: "p", long: "q/p"])
    }

    /// A path written with "." or ".." names the same file.
    @Test func samePathWrittenTwoWaysIsOneFile() {
        let plain = file("/project/docs/a.txt")
        let dotted = file("/project/docs/../docs/a.txt")
        #expect(EditorTabFolderHint.hints(for: [plain, dotted]).isEmpty)
    }

    @Test func parentFoldersAreInnermostFirst() {
        #expect(EditorTabFolderHint.parentFolders(of: file("/a/b/c.txt")) == ["b", "a"])
        #expect(EditorTabFolderHint.hint([], others: [["a"]]) == nil)
    }
}
