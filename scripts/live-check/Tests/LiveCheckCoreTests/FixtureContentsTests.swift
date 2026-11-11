import LiveCheckCore
import Testing

struct FixtureContentsTests {
    @Test func sampleSwiftMatchesTheUsersScriptWithoutTrailingNewline() {
        let lines = FixtureContents.sampleSwift.components(separatedBy: "\n")
        #expect(lines.first == "struct Sample {")
        #expect(lines.last == "}")
        #expect(!FixtureContents.sampleSwift.hasSuffix("\n"))
        #expect(lines.contains("\treturn \"\\(label): \\(hidden) and value again\""))
        #expect(lines.contains("    let label = \"value (in a string)\""))
        let long = "    func longLine() -> String { \"This line is long on purpose so that soft wrap has something to "
            + "wrap inside the editor panel, with value at the end\" }"
        #expect(lines.contains(long))
        #expect(lines.count == 11)
    }

    @Test func readmeLinksAndImagesWithoutTrailingNewline() {
        let readme = FixtureContents.readme
        #expect(!readme.hasSuffix("\n"))
        #expect(readme.contains("- [Guide](docs/guide.md)"))
        #expect(readme.contains("- [Website](https://example.com)"))
        #expect(readme.contains("![Stripes](stripes.png)"))
        #expect(readme.hasSuffix("![Build status](https://example.com/badge.png)"))
    }

    @Test func otherFilesEndWithANewline() {
        #expect(FixtureContents.guide == "# Guide\n\nOpened from a relative link.\n")
        #expect(FixtureContents.standInScript == "#!/bin/sh\necho stand-in running\nsleep 5\n")
        #expect(FixtureContents.openLaterReadme("one") == "folder one\n")
    }

    @Test func gitDataIsNeutral() {
        #expect(FixtureContents.authorName == "Sample Author")
        #expect(FixtureContents.authorEmail.hasSuffix(".invalid"))
        #expect(FixtureContents.aheadCommit
            == "Extend notes with a longer first line to check the amend field width")
        #expect(FixtureContents.projectNames == ["p1", "p2", "p3", "p4", "p5", "p6", "p7", "p8"])
    }
}
