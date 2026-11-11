import Foundation

/// The descendants of one process in `ps -axo pid=,ppid=,args=` output (read-only), to see whether `claude` still
/// runs under the copy's terminal before anything else is typed there.
public struct V1ProcessTree: Sendable, Equatable {
    public struct Row: Sendable, Equatable {
        public let pid: Int32
        public let parent: Int32
        public let arguments: String
    }

    public let rows: [Row]

    public init(psOutput: String) {
        rows = psOutput.split(whereSeparator: \.isNewline).compactMap(Self.row)
    }

    /// Every process below `root` (children, their children…).
    public func descendants(of root: Int32) -> [Row] {
        var found: [Row] = []
        var frontier: Set<Int32> = [root]
        while !frontier.isEmpty {
            let next = rows.filter { frontier.contains($0.parent) && $0.pid != root }
            let new = next.filter { row in !found.contains(row) }
            found += new
            frontier = Set(new.map(\.pid))
        }
        return found
    }

    /// A descendant of `root` with an argument named `name` or ending in `/<name>`, or naming a `<name>-code`
    /// package path (an npm install runs `node …/claude-code/cli.js`). Broad on purpose: a false "still runs" only
    /// stops the check, a false "gone" would let a typed line reach the program.
    public func hasDescendant(of root: Int32, named name: String) -> Bool {
        descendants(of: root).contains { row in
            row.arguments.split(separator: " ").contains { word in
                word == name || word.hasSuffix("/\(name)") || word.contains("/\(name)-code/")
            }
        }
    }

    private static func row(_ line: Substring) -> Row? {
        let fields = line.split(separator: " ", maxSplits: 2, omittingEmptySubsequences: true)
        guard fields.count == 3, let pid = Int32(fields[0]), let parent = Int32(fields[1]) else { return nil }
        return Row(pid: pid, parent: parent, arguments: String(fields[2]))
    }
}
