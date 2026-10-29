import Foundation
@testable import Kite
import Testing

struct RecentProjectsListTests {
    private func folder(_ name: String) -> URL {
        URL(filePath: "/projects/\(name)", directoryHint: .isDirectory)
    }

    @Test func insertPutsNewestFirst() {
        let list = RecentProjectsList(urls: []).inserting(folder("a")).inserting(folder("b"))
        #expect(list.urls == [folder("b"), folder("a")])
    }

    @Test func reinsertingMovesToFrontWithoutDuplicates() {
        let list = RecentProjectsList(urls: [folder("a"), folder("b"), folder("c")]).inserting(folder("c"))
        #expect(list.urls == [folder("c"), folder("a"), folder("b")])
    }

    @Test func trailingSlashVariantCountsAsDuplicate() {
        let withoutSlash = URL(filePath: "/projects/a", directoryHint: .notDirectory)
        let list = RecentProjectsList(urls: [folder("a"), folder("b")]).inserting(withoutSlash)
        #expect(list.urls.count == 2)
        #expect(list.urls.first == withoutSlash)
    }

    @Test func capDropsOldest() {
        var list = RecentProjectsList(urls: [])
        for index in 0 ... Limits.maxRecentProjects {
            list = list.inserting(folder("p\(index)"))
        }
        #expect(list.urls.count == Limits.maxRecentProjects)
        #expect(list.urls.first == folder("p\(Limits.maxRecentProjects)"))
        #expect(!list.urls.contains(folder("p0")))
    }

    @Test func initDeduplicatesAndCaps() {
        let list = RecentProjectsList(urls: [folder("a"), folder("b"), folder("a"), folder("c")], limit: 2)
        #expect(list.urls == [folder("a"), folder("b")])
    }

    @Test func removeDropsOnlyThatURL() {
        let list = RecentProjectsList(urls: [folder("a"), folder("b"), folder("c")]).removing(folder("b"))
        #expect(list.urls == [folder("a"), folder("c")])
    }

    @Test func removeMissingURLIsNoOp() {
        let list = RecentProjectsList(urls: [folder("a")])
        #expect(list.removing(folder("z")) == list)
    }
}
