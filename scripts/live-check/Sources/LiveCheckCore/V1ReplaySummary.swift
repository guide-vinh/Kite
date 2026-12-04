import Foundation

/// Decides V1.replay from `make replay-claude` output: the entry test's per-file comparison lines
/// ("LocalClaude replay: <file>: checkpoints N; screen 0, text 0, attributes 0, cursor 0, modes 0, replies 0;
/// self-consistent yes") and its final "LocalClaude replay: done, N recording(s)" line. A recording renders correctly
/// when its screen, text, attributes and cursor differences against the reference are all 0 at every checkpoint and the
/// replay is self-consistent; mode and reply differences are not rendering and are reported only.
public struct V1ReplaySummary: Sendable, Equatable {
    public struct File: Sendable, Equatable {
        public let name: String
        public let counts: [String: Int]
        public let selfConsistent: Bool

        public var rendersCorrectly: Bool {
            selfConsistent && V1ReplaySummary.renderCategories.allSatisfy { counts[$0] == 0 }
        }
    }

    public static let renderCategories = ["screen", "text", "attributes", "cursor"]
    static let prefix = "LocalClaude replay: "

    public let files: [File]
    public let doneCount: Int?

    public init(output: String) {
        var files: [File] = []
        var done: Int?
        for line in output.split(whereSeparator: \.isNewline) {
            guard let start = line.range(of: Self.prefix) else { continue }
            let rest = line[start.upperBound...]
            if rest.hasPrefix("done, ") {
                done = Int(rest.dropFirst("done, ".count).prefix(while: \.isNumber))
            } else if let file = Self.file(rest) {
                files.append(file)
            }
        }
        self.files = files
        doneCount = done
    }

    /// Pass: the done line, at least one recording, one comparison line per recording, each rendering correctly.
    public var passes: Bool {
        guard let doneCount, doneCount > 0, files.count == doneCount else { return false }
        return files.allSatisfy(\.rendersCorrectly)
    }

    private static func file(_ rest: Substring) -> File? {
        guard let marker = rest.range(of: ": checkpoints ") else { return nil }
        let name = String(rest[..<marker.lowerBound])
        let sections = rest[marker.upperBound...].components(separatedBy: "; ")
        guard sections.count == 3 else { return nil }
        var counts: [String: Int] = [:]
        for pair in sections[1].components(separatedBy: ", ") {
            let fields = pair.split(separator: " ")
            if fields.count == 2, let value = Int(fields[1]) {
                counts[String(fields[0])] = value
            }
        }
        return File(name: name, counts: counts, selfConsistent: sections[2] == "self-consistent yes")
    }
}
