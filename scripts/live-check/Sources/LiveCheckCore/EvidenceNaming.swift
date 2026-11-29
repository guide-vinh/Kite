import Foundation

/// Names inside an evidence folder: `<id>.png` for a check's first screenshot, `<id>-2.png`, `<id>-3.png`… after it,
/// plus the results files and the log. The folder name is `yyyyMMdd-HHmm` of the run's start (local time), with
/// `-2`, `-3`… added when an earlier run of the same minute already has that folder (AXPROBE: a second run in one
/// minute wrote over the first one's log and screenshots).
public enum EvidenceNaming {
    public static let resultsMarkdown = "results.md"
    public static let resultsText = "results.txt"
    public static let log = "run.log"
    public static let stampFormat = "yyyyMMdd-HHmm"

    /// `index` counts from 1.
    public static func screenshotName(checkID: String, index: Int) -> String {
        let safe = checkID.map { $0.isLetter || $0.isNumber || $0 == "." || $0 == "-" ? $0 : "_" }
        let base = String(safe)
        return index <= 1 ? "\(base).png" : "\(base)-\(index).png"
    }

    /// The copy's stacks after a FAIL while it did not answer Accessibility (`CopyHangProbe`, brief LC4).
    public static func hangSampleName(checkID: String) -> String {
        let safe = checkID.map { $0.isLetter || $0.isNumber || $0 == "." || $0 == "-" ? $0 : "_" }
        return "\(String(safe))-hang-sample.txt"
    }

    /// `explore`'s dump name, to the second so two explores in one minute do not collide.
    public static let exploreStampFormat = "yyyyMMdd-HHmmss"

    public static func folderName(for date: Date, timeZone: TimeZone) -> String {
        stamp(date, timeZone: timeZone, format: stampFormat)
    }

    /// `folderName(for:timeZone:)`, or the first of `<stamp>-2`, `<stamp>-3`… that `isTaken` does not claim.
    public static func uniqueFolderName(
        for date: Date, timeZone: TimeZone, isTaken: (String) -> Bool
    ) -> String {
        let base = folderName(for: date, timeZone: timeZone)
        guard isTaken(base) else { return base }
        var index = 2
        while isTaken("\(base)-\(index)") {
            index += 1
        }
        return "\(base)-\(index)"
    }

    /// `explore-<yyyyMMdd-HHmmss>.txt`.
    public static func exploreFileName(for date: Date, timeZone: TimeZone) -> String {
        "explore-\(stamp(date, timeZone: timeZone, format: exploreStampFormat)).txt"
    }

    private static func stamp(_ date: Date, timeZone: TimeZone, format: String) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = timeZone
        formatter.dateFormat = format
        return formatter.string(from: date)
    }
}
