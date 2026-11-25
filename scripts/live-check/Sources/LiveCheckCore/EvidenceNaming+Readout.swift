import Foundation

/// The AX/state readout text files of a check (brief LC2: each check records a window crop AND a readout), next to
/// the screenshots: `<id>-ax.txt` for the first, `<id>-ax-2.txt`, `<id>-ax-3.txt`… after it.
public extension EvidenceNaming {
    static let readoutSuffix = "-ax"
    static let readoutExtension = "txt"

    /// `index` counts from 1.
    static func readoutName(checkID: String, index: Int) -> String {
        let screenshot = screenshotName(checkID: checkID, index: 1)
        let base = String(screenshot.dropLast(".png".count)) + readoutSuffix
        return index <= 1 ? "\(base).\(readoutExtension)" : "\(base)-\(index).\(readoutExtension)"
    }
}
