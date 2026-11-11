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

    public static func folderName(for date: Date, timeZone: TimeZone) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = timeZone
        formatter.dateFormat = stampFormat
        return formatter.string(from: date)
    }
}
