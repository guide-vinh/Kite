import CoreKit
import EditorKit
import Testing

struct ConflictDiffBuilderTests {
    private let file = """
    1
    2
    3
    4
    5
    <<<<<<< HEAD
    ours
    =======
    theirs
    >>>>>>> other
    6
    7
    8
    9
    10

    """

    @Test func markersAreAddedLinesWithContext() throws {
        let hunks = ConflictDiffBuilder.hunks(text: file)
        #expect(hunks.count == 1)
        let hunk = try #require(hunks.first)
        #expect(hunk.lines.map(\.kind) == [.context, .context, .context]
            + Array(repeating: GitDiffLineKind.addition, count: 5) + [.context, .context, .context])
        #expect(hunk.lines[3].text == "<<<<<<< HEAD")
        #expect(hunk.lines[7].text == ">>>>>>> other")
        #expect(hunk.newStart == 3)
        #expect(hunk.oldStart == 3)
        #expect(hunk.lines[8].newLineNumber == 11)
        #expect(hunk.lines[8].oldLineNumber == 6)
        #expect(DiffStats(hunks: hunks) == DiffStats(added: 5, removed: 0))
    }

    @Test func noEmphasisOnConflictRows() {
        let document = DiffRowBuilder.document(hunks: ConflictDiffBuilder.hunks(text: file), language: .plainText)
        let isPlain = document.unified.rows.allSatisfy(\.emphasis.isEmpty)
        #expect(isPlain)
    }

    @Test func nearbyRegionsShareAHunkAndFarOnesDoNot() {
        let region = "<<<<<<< a\nx\n=======\ny\n>>>>>>> b\n"
        let near = region + "gap\n" + region
        let far = region + String(repeating: "gap\n", count: 20) + region
        #expect(ConflictDiffBuilder.hunks(text: near).count == 1)
        let hunks = ConflictDiffBuilder.hunks(text: far)
        #expect(hunks.count == 2)
        #expect(hunks[1].oldStart == 5 + 17 + 1 - 5)
    }

    @Test func anUnclosedRegionRunsToTheEnd() {
        let hunks = ConflictDiffBuilder.hunks(text: "a\n<<<<<<< x\nb\n")
        #expect(DiffStats(hunks: hunks).added == 2)
    }

    @Test func aFileWithoutMarkersHasNoHunks() {
        #expect(ConflictDiffBuilder.hunks(text: "plain\ntext\n").isEmpty)
        #expect(ConflictDiffBuilder.hunks(text: "").isEmpty)
        #expect(ConflictDiffBuilder.document(text: "plain\n", language: .plainText) == nil)
        #expect(ConflictDiffBuilder.regionCount(text: "plain\n") == 0)
    }

    /// UX2-42: the markers, our side and their side each have their own row kind, not "added".
    @Test func markersOursAndTheirsAreToldApart() throws {
        let document = try #require(ConflictDiffBuilder.document(text: file, language: .plainText))
        let kinds = document.unified.rows.map(\.kind)
        #expect(kinds == [.hunk, .context, .context, .context, .conflictMarker, .conflictOurs, .conflictMarker,
                          .conflictTheirs, .conflictMarker, .context, .context, .context])
        #expect(document.splitNew.rows.map(\.kind) == kinds)
        #expect(!document.splitOld.rows.contains { $0.kind == .added || $0.kind == .conflictOurs })
        #expect(document.stats == DiffStats(added: 5, removed: 0))
    }

    @Test func aDiff3BaseSectionIsNeitherSide() throws {
        let text = "<<<<<<< HEAD\nours\n||||||| base\nbase\n=======\ntheirs\n>>>>>>> other\n"
        let document = try #require(ConflictDiffBuilder.document(text: text, language: .plainText))
        #expect(document.unified.rows.dropFirst().map(\.kind) == [
            .conflictMarker, .conflictOurs, .conflictMarker, .context, .conflictMarker, .conflictTheirs,
            .conflictMarker,
        ])
    }

    @Test func regionsAreCountedOpenOnesIncluded() {
        let region = "<<<<<<< a\nx\n=======\ny\n>>>>>>> b\n"
        #expect(ConflictDiffBuilder.regionCount(text: file) == 1)
        #expect(ConflictDiffBuilder.regionCount(text: region + "gap\n" + region) == 2)
        #expect(ConflictDiffBuilder.regionCount(text: region + "<<<<<<< c\nz\n") == 2)
    }
}
