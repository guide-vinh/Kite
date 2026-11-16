// render-diff — compares two snapshot render folders and groups the changed images (brief RV1-P2, item 4).
//
// Usage: render-diff <dirA> <dirB> [--tolerance n]        (`make render-diff A=… B=…` builds it in release)
//
// Every file name present in both folders is compared. Equal bytes are identical without decoding. `.png` files
// that differ are decoded (ImageIO, sRGB RGBA) and compared pixel by pixel: a pixel is changed when a channel differs
// by more than the tolerance (default 0); an image whose pixels all match is identical. Other files (`.txt` layout
// dumps) are compared as text. Output:
//   identical: …, differ: … (… images, … text), only in A: …, only in B: …, clusters: …, outliers: …
//   cluster 1: 412 images, box ≈ (x,y,w,h) at 3024×1724, families: tabs (40), max (12), +9 more; e.g. a, b, c
//   outliers: N, then one image per line with its box (and images whose sizes differ)
//   text differs / unreadable / only in A / only in B: the names (20 at most, then "+N more")
//
// Clustering rule (ClusterRule, single linkage within one image size):
//   - two changed images of the same size join when their changed-pixel boxes overlap with an intersection over
//     union of at least 0.5 (`standardMinimumOverlap`): the same region changed, whatever the screen;
//   - or when they show the same screen family (the name without light/dark, en/vi, text size and theme tokens) and
//     their boxes are at most 3% of the image's longer side apart (`standardFamilyGapFraction`): one screen whose
//     change moves a little between variants (Vietnamese text is longer, Extra Large is bigger);
//   - images of different sizes never join (a box means different things at another size).
// A cluster's box is the median of each edge over its images. An image that joins no other is an outlier: a change
// that happened in one place only, worth a close look. Exit status: 0 when the folders match, 1 when anything
// differs or is missing on one side, 2 on a usage or folder error.

import Foundation
import RenderDiffCore

let console = Console()
do {
    let arguments = try Arguments(Array(CommandLine.arguments.dropFirst()))
    let pairing = try FolderPairing(
        namesInA: FolderComparer.names(in: arguments.folderA),
        namesInB: FolderComparer.names(in: arguments.folderB)
    )
    let comparer = FolderComparer(
        folderA: arguments.folderA,
        folderB: arguments.folderB,
        tolerance: arguments.tolerance
    )
    let report = await RenderDiffReport(pairing: pairing, results: comparer.compareAll(pairing.common))
    console.write(report.lines)
    exit(report.isClean ? ExitCode.clean : ExitCode.differs)
} catch {
    console.writeError(error.localizedDescription)
    exit(ExitCode.failure)
}
