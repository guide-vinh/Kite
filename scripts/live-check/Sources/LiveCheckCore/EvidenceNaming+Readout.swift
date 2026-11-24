import Foundation

/// Names of the AX / state readout text files next to a check's screenshots: `<id>-ax.txt` for the first,
/// `<id>-ax-2.txt`, `<id>-ax-3.txt`… after it (the same safe id as `screenshotName`).
public extension EvidenceNaming {
    static let readoutSuffix = "-ax"
    static let readoutExtension = "txt"

    /// `index` counts from 1.
    static func readoutName(checkID: String, index: Int) -> String {
        let base = String(screenshotName(checkID: checkID, index: 1).dropLast(".png".count))
        let numbered = index <= 1 ? base + readoutSuffix : "\(base)\(readoutSuffix)-\(index)"
        return "\(numbered).\(readoutExtension)"
    }
}
