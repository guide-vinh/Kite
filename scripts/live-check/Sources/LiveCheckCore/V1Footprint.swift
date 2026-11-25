import Foundation

/// The physical footprint of a process from `footprint <pid>` ("phys_footprint: 2528 KB") or, as a fallback,
/// `vmmap --summary <pid>` ("Physical footprint:         123.4M"), in bytes.
public enum V1Footprint {
    public static func bytes(fromFootprint output: String) -> Int64? {
        for line in output.split(whereSeparator: \.isNewline) {
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            guard trimmed.hasPrefix("phys_footprint:") else { continue }
            let fields = trimmed.dropFirst("phys_footprint:".count).split(separator: " ")
            guard fields.count == 2, let value = Double(fields[0]), let unit = multiplier(String(fields[1]))
            else { return nil }
            return Int64(value * unit)
        }
        return nil
    }

    public static func bytes(fromVmmap output: String) -> Int64? {
        for line in output.split(whereSeparator: \.isNewline) {
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            guard trimmed.hasPrefix("Physical footprint:"), !trimmed.hasPrefix("Physical footprint (peak)") else {
                continue
            }
            let text = trimmed.dropFirst("Physical footprint:".count).trimmingCharacters(in: .whitespaces)
            guard let suffix = text.last, let unit = multiplier(String(suffix)),
                  let value = Double(text.dropLast()) else { return nil }
            return Int64(value * unit)
        }
        return nil
    }

    /// `123.4 MiB`.
    public static func text(bytes: Int64) -> String {
        let mebibytes = Double(bytes) / (kibi * kibi)
        return mebibytes.formatted(.number.precision(.fractionLength(1)).locale(Locale(identifier: "en_US_POSIX")))
            + " MiB"
    }

    private static func multiplier(_ unit: String) -> Double? {
        switch unit {
        case "B": 1
        case "KB", "K": kibi
        case "MB", "M": kibi * kibi
        case "GB", "G": kibi * kibi * kibi
        default: nil
        }
    }

    private static let kibi = 1024.0
}
