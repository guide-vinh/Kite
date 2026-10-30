import CoreKit
import Testing

struct GlobFilterTests {
    @Test func emptyFilterAcceptsEverything() {
        let filter = GlobFilter(includes: [" ", ""], excludes: [])
        #expect(filter.isEmpty)
        #expect(filter.accepts("a/b.txt"))
    }

    @Test func patternWithoutSlashMatchesTheFileName() {
        let filter = GlobFilter(includes: ["*.swift"], excludes: [])
        #expect(filter.accepts("Sources/App/main.swift"))
        #expect(!filter.accepts("Sources/swift/readme.md"))
    }

    @Test func patternWithSlashMatchesTheRelativePath() {
        let filter = GlobFilter(includes: ["Sources/*"], excludes: [])
        #expect(filter.accepts("Sources/App/main.swift"))
        #expect(!filter.accepts("Tests/App/main.swift"))
    }

    @Test func excludeWinsOverInclude() {
        let filter = GlobFilter(includes: ["*.swift"], excludes: ["*Tests.swift", "vendor/*"])
        #expect(filter.accepts("a/Model.swift"))
        #expect(!filter.accepts("a/ModelTests.swift"))
        #expect(!filter.accepts("vendor/x/Lib.swift"))
    }

    @Test func anyIncludeMatchIsEnough() {
        let filter = GlobFilter(includes: ["*.md", "*.txt"], excludes: [])
        #expect(filter.accepts("notes.txt"))
        #expect(filter.accepts("tệp mới.md"))
        #expect(!filter.accepts("a.swift"))
    }
}
