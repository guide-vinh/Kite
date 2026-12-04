import Foundation

/// Decides V1.replay from `make replay-claude` output: the entry test's per-file report lines
/// ("LocalClaude replay: <file>: report in reports/<name>.txt") and its final
/// "LocalClaude replay: done, N recording(s)" line. Each scrubbed recording is re-verified and inventoried; since
/// TE-MIG-05 there is no second engine to compare against, so a recording passes when it replays and its report is
/// written.
public struct V1ReplaySummary: Sendable, Equatable {
    static let prefix = "LocalClaude replay: "
    static let reportMarker = ": report in "

    /// The recordings that wrote a report, in output order.
    public let files: [String]
    public let doneCount: Int?

    public init(output: String) {
        var files: [String] = []
        var done: Int?
        for line in output.split(whereSeparator: \.isNewline) {
            guard let start = line.range(of: Self.prefix) else { continue }
            let rest = line[start.upperBound...]
            if rest.hasPrefix("done, ") {
                done = Int(rest.dropFirst("done, ".count).prefix(while: \.isNumber))
            } else if let marker = rest.range(of: Self.reportMarker) {
                files.append(String(rest[..<marker.lowerBound]))
            }
        }
        self.files = files
        doneCount = done
    }

    /// Pass: the done line, at least one recording, and one report line per recording (no file twice).
    public var passes: Bool {
        guard let doneCount, doneCount > 0 else { return false }
        return files.count == doneCount && Set(files).count == files.count
    }
}
