import CoreGraphics
import LiveCheckCore
import Testing

/// SPLIT: the `SP.*` catalog entries, the bands' judgements and the edge drop point; and the touch watch the split
/// live run guards with (`TouchWatchPolicy`, copied from IDLEWIN).
struct SplitTests {
    static let ids = ["SP.keys", "SP.edge", "SP.relaunch"]
    static let withManualParts = ["SP.edge"]

    @Test func theChecksComeLastAndNeedInput() throws {
        let catalog = CheckCatalog()
        #expect(Array(catalog.ids.dropLast(1).suffix(Self.ids.count)) == Self.ids) // A3.script comes last
        #expect(catalog.selection(Self.ids).unknown.isEmpty)
        #expect(Self.ids.allSatisfy { CheckInputNeed.of($0) == .needsInput })
        #expect(try #require(catalog.check(id: "SP.edge")).manualParts.joined().contains("highlight"))
        #expect(try #require(catalog.check(id: "SP.keys")).expected.contains("Editor tabs"))
    }

    @Test func splitMeansEachFileOnlyInItsBand() {
        let left = "Sample.swift", right = "README.md"
        #expect(SplitPanes.isSplit([[left], [right]], left: left, right: right))
        #expect(SplitPanes.isSplit([[left, "stripes.png"], [right]], left: left, right: right))
        #expect(!SplitPanes.isSplit([[left, right]], left: left, right: right))
        #expect(!SplitPanes.isSplit([[right], [left]], left: left, right: right))
        #expect(!SplitPanes.isSplit([[left, right], [right]], left: left, right: right))
        #expect(!SplitPanes.isSplit([[left], [right], []], left: left, right: right))
    }

    @Test func joinedMeansOneBandWithEveryFile() {
        #expect(SplitPanes.isJoined([["a", "b"]], files: ["a", "b"]))
        #expect(SplitPanes.isJoined([["b", "c", "a"]], files: ["a", "b"]))
        #expect(!SplitPanes.isJoined([["a"], ["b"]], files: ["a", "b"]))
        #expect(!SplitPanes.isJoined([["a"]], files: ["a", "b"]))
        #expect(!SplitPanes.isJoined([], files: ["a"]))
        #expect(SplitPanes.describe([["a", "b"], ["c"]]) == "[a, b] | [c]")
        #expect(SplitPanes.describe([]) == "no band")
    }

    @Test func edgeDropPointIsInTheRightQuarterBelowTheBand() throws {
        let band = CGRect(x: 300, y: 40, width: 800, height: 36)
        let point = try #require(SplitPanes.edgeDropPoint(band: band, contentBottom: 676))
        #expect(point.x == 300 + 800 * 0.9)
        #expect(point.x > band.minX + band.width * 0.75) // Inside the right edge zone (the area's last quarter).
        #expect(abs(point.y - (band.maxY + 300)) < 0.001)
        #expect(point.y > band.maxY)
        #expect(SplitPanes.edgeDropPoint(band: band, contentBottom: band.maxY) == nil)
    }

    // MARK: Touch watch (IDLEWIN's `TouchWatchPolicy`)

    static let home = (x: 100.0, y: 200.0)

    static func sample(at seconds: Double, cursor: (x: Double, y: Double) = home, last: [String: Double] = [:])
        -> TouchWatchPolicy.Sample
    {
        let quiet = Dictionary(uniqueKeysWithValues: (TouchWatchPolicy.keyKinds + TouchWatchPolicy.pointerKinds)
            .map { ($0, seconds + 30) })
        return TouchWatchPolicy.Sample(
            secondsSinceStart: seconds, cursor: cursor, secondsSinceLast: quiet.merging(last) { $1 }
        )
    }

    @Test func quietMacIsUntouched() {
        let policy = TouchWatchPolicy(watchesPointer: true, startCursor: Self.home)
        #expect(policy.touch(in: Self.sample(at: 5)) == nil)
        #expect(policy.touch(in: Self.sample(at: 5, cursor: (101, 201))) == nil)
    }

    @Test func aKeyAfterTheStartIsATouch() {
        let policy = TouchWatchPolicy(watchesPointer: false, startCursor: Self.home)
        #expect(policy.touch(in: Self.sample(at: 5, last: ["key": 1])) != nil)
        #expect(policy.touch(in: Self.sample(at: 5, last: ["modifier key": 0.5])) != nil)
        #expect(policy.touch(in: Self.sample(at: 5, last: ["key": 4.9])) == nil)
    }

    @Test func pointerCountsOnlyWithThePointerGuard() {
        let moved = Self.sample(at: 5, cursor: (140, 200), last: ["mouse down": 1])
        #expect(TouchWatchPolicy(watchesPointer: false, startCursor: Self.home).touch(in: moved) == nil)
        let guarded = TouchWatchPolicy(watchesPointer: true, startCursor: Self.home)
        #expect(guarded.touch(in: moved) != nil)
        #expect(guarded.touch(in: Self.sample(at: 5, cursor: (140, 200)))?.contains("cursor") == true)
    }
}
