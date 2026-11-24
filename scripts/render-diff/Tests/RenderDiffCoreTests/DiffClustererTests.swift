import RenderDiffCore
import Testing

struct DiffClustererTests {
    private static let screen = PixelSize(width: 3024, height: 1724)
    private static let strip = PixelBox(x: 300, y: 1500, width: 1200, height: 60)

    private func image(_ name: String, _ box: PixelBox, size: PixelSize = screen) -> ImageDifference {
        ImageDifference(name: name, size: size, box: box, changedPixels: box.area / 2)
    }

    @Test func sameRegionAcrossScreensIsOneCluster() {
        let images = [
            image("terminal-kiteSky-medium-light.png", Self.strip),
            image("git-diff-paper-medium-dark.png", PixelBox(x: 310, y: 1505, width: 1190, height: 55)),
            image("settings-fern-extraLarge-vi-dark.png", PixelBox(x: 290, y: 1495, width: 1220, height: 70)),
        ]
        let result = DiffClusterer.cluster(images)
        #expect(result.clusters.count == 1)
        #expect(result.clusters.first?.members.count == 3)
        #expect(result.outliers.isEmpty)
    }

    @Test func lonelyRegionIsAnOutlier() {
        let images = [
            image("a-light.png", Self.strip),
            image("b-dark.png", Self.strip),
            image("c-light.png", PixelBox(x: 2800, y: 20, width: 100, height: 30)),
        ]
        let result = DiffClusterer.cluster(images)
        #expect(result.clusters.map { $0.members.map(\.name) } == [["a-light.png", "b-dark.png"]])
        #expect(result.outliers.map(\.name) == ["c-light.png"])
    }

    @Test func sameFamilyJoinsWhenBoxesAreNearButNotOverlapping() {
        let english = image("rename-en-light.png", PixelBox(x: 100, y: 100, width: 200, height: 20))
        let vietnamese = image("rename-vi-light.png", PixelBox(x: 100, y: 130, width: 260, height: 20))
        let otherScreen = image("history-vi-light.png", PixelBox(x: 100, y: 130, width: 260, height: 20))
        #expect(english.box.overlapRatio(with: vietnamese.box) == 0)
        let result = DiffClusterer.cluster([english, vietnamese])
        #expect(result.clusters.count == 1)
        let unrelated = DiffClusterer.cluster([english, otherScreen])
        #expect(unrelated.clusters.isEmpty)
        #expect(unrelated.outliers.count == 2)
    }

    @Test func differentSizesNeverJoin() {
        let small = PixelSize(width: 1512, height: 862)
        let result = DiffClusterer.cluster([
            image("x-light.png", Self.strip),
            image("x-dark.png", Self.strip, size: small),
        ])
        #expect(result.clusters.isEmpty)
        #expect(result.outliers.count == 2)
    }

    @Test func clustersAreOrderedBySizeAndReportTypicalBox() {
        let top = PixelBox(x: 0, y: 0, width: 100, height: 40)
        let images = ["p", "q"].map { image("\($0)-light.png", top) }
            + ["r", "s", "t"].map { image("\($0)-dark.png", Self.strip) }
        let result = DiffClusterer.cluster(images)
        #expect(result.clusters.map(\.members.count) == [3, 2])
        #expect(result.clusters.first?.typicalBox == Self.strip)
        #expect(result.clusters.first?.size == Self.screen)
    }

    @Test func samplesPreferDistinctFamilies() {
        let names = ["a-1-light.png", "a-1-dark.png", "a-2-light.png", "b-light.png", "c-light.png", "c-dark.png"]
        let cluster = DiffCluster(members: names.map { image($0, Self.strip) })
        #expect(cluster.samples.count == DiffCluster.sampleCount)
        #expect(Set(cluster.samples.map(ScreenFamily.family(of:))).count == 3)
        #expect(cluster.families.first?.count == 2)
    }
}
