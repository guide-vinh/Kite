import Foundation

/// Names inside an evidence folder: `<id>.png` for a check's first screenshot, `<id>-2.png`, `<id>-3.png`… after it,
/// plus the results files and the log. The folder name is `yyyyMMdd-HHmm` of the run's start (local time).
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
