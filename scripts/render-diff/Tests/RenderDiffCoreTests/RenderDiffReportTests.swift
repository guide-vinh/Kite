import RenderDiffCore
import Testing

struct RenderDiffReportTests {
    private static let size = PixelSize(width: 200, height: 100)

    private func differs(_ name: String, _ box: PixelBox) -> PairResult {
        .imageDiffers(ImageDifference(name: name, size: Self.size, box: box, changedPixels: box.area))
    }

    private var report: RenderDiffReport {
        let pairing = FolderPairing(
            namesInA: ["a-light.png", "b-dark.png", "c-light.png", "d.png", "e.txt", "same.png", "gone.png"],
            namesInB: ["a-light.png", "b-dark.png", "c-light.png", "d.png", "e.txt", "same.png", "new.png"]
        )
        let strip = PixelBox(x: 10, y: 80, width: 150, height: 10)
        let results: [String: PairResult] = [
            "a-light.png": differs("a-light.png", strip),
            "b-dark.png": differs("b-dark.png", strip),
            "c-light.png": differs("c-light.png", PixelBox(x: 180, y: 0, width: 10, height: 10)),
            "d.png": .sizeMismatch(Self.size, PixelSize(width: 210, height: 100)),
            "e.txt": .textDiffers,
            "same.png": .identical,
        ]
        return RenderDiffReport(pairing: pairing, results: results)
    }

    @Test func countsLineCountsEveryKind() {
        #expect(report.lines.first
            == "identical: 1, differ: 5 (4 images, 1 text), only in A: 1, only in B: 1, clusters: 1, outliers: 2")
    }

    @Test func oneLinePerClusterWithSamples() {
        let line = report.lines.first { $0.hasPrefix("cluster 1:") }
        #expect(line == "cluster 1: 2 images, box ≈ (10,80,150,10) at 200×100, families: a (1), b (1); "
            + "e.g. a-light.png, b-dark.png")
    }

    @Test func outliersListBoxAndSizeChanges() {
        let lines = report.lines
        let start = lines.firstIndex(of: "outliers: 2")
        #expect(start != nil)
        if let start {
            #expect(lines[start + 1] == "  c-light.png: box (180,0,10,10) at 200×100, 100 px")
            #expect(lines[start + 2] == "  d.png: size 200×100 in A, 210×100 in B")
        }
    }

    @Test func listsTextAndOneSidedFiles() {
        let lines = report.lines
        #expect(lines.contains("text differs: 1"))
        #expect(lines.contains("  e.txt"))
        #expect(lines.contains("only in A: 1"))
        #expect(lines.contains("  gone.png"))
        #expect(lines.contains("  new.png"))
        #expect(!report.isClean)
    }

    @Test func longListsAreCut() {
        let names = (0 ..< 25).map { "only-\($0).png" }
        let lines = RenderDiffReport(pairing: FolderPairing(namesInA: names, namesInB: []), results: [:]).lines
        #expect(lines.contains("  +5 more"))
    }

    @Test func matchingFoldersAreClean() {
        let pairing = FolderPairing(namesInA: ["x.png"], namesInB: ["x.png"])
        #expect(RenderDiffReport(pairing: pairing, results: ["x.png": .identical]).isClean)
    }
}
