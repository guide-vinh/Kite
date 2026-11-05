import Foundation
@testable import Kite
import Testing

/// The editor path bar's crumbs (`Breadcrumb.segments`): the project name, the folders below the project root, then
/// the file, the last one marked; pure URL work, no disk access.
struct BreadcrumbTests {
    private let root = URL(filePath: "/work/Kite", directoryHint: .isDirectory)

    private func titles(_ path: String, root: URL? = nil, name: String = "Kite") -> [String] {
        Breadcrumb.segments(
            for: URL(filePath: path, directoryHint: .notDirectory), projectRoot: root ?? self.root, projectName: name
        ).map(\.title)
    }

    @Test func nestedFileStartsWithTheProjectName() {
        #expect(titles("/work/Kite/Packages/EditorKit/Sources/WordCounter.swift")
            == ["Kite", "Packages", "EditorKit", "Sources", "WordCounter.swift"])
    }

    @Test func onlyTheLastCrumbIsMarkedLast() {
        let segments = Breadcrumb.segments(
            for: URL(filePath: "/work/Kite/App/Views/A.swift"), projectRoot: root, projectName: "Kite"
        )
        #expect(segments.map(\.isLast) == [false, false, false, true])
    }

    @Test func fileAtTheRootHasTwoCrumbs() {
        #expect(titles("/work/Kite/README.md") == ["Kite", "README.md"])
    }

    /// The project's display name is used, not the folder's (they can differ).
    @Test func theProjectNameReplacesTheRootFolder() {
        #expect(titles("/work/Kite/Makefile", name: "Kite (main)") == ["Kite (main)", "Makefile"])
    }

    @Test func spacesUnicodeAndDotsInNamesAreKept() {
        #expect(titles("/work/Kite/thư mục/my file.tar.gz") == ["Kite", "thư mục", "my file.tar.gz"])
    }

    @Test func dotDotComponentsAreResolved() {
        #expect(titles("/work/Kite/App/../docs/a.md") == ["Kite", "docs", "a.md"])
    }

    /// A sibling folder whose name starts like the root is not inside the project.
    @Test func aSiblingWithTheSamePrefixIsOutsideTheProject() {
        #expect(titles("/work/Kite2/a.swift") == ["work", "Kite2", "a.swift"])
    }

    @Test func aFileOutsideTheProjectShowsItsWholePath() {
        #expect(titles("/tmp/notes.txt") == ["tmp", "notes.txt"])
    }

    @Test func aRootGivenWithoutTrailingSlashWorksTheSame() {
        let plainRoot = URL(filePath: "/work/Kite")
        #expect(titles("/work/Kite/a/b.swift", root: plainRoot) == ["Kite", "a", "b.swift"])
    }
}
