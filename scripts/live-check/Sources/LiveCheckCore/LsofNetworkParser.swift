import Foundation

/// Pure parser of `lsof -nP -a -p <pid> -i` output (columns COMMAND PID USER FD TYPE DEVICE SIZE/OFF NODE NAME).
/// The NODE column is the protocol; NAME is `local->remote (STATE)`, or `local` / `local (STATE)` when not connected.
/// The header line and lines without a TCP/UDP node are skipped.
public enum LsofNetworkParser {
    static let protocols: Set<String> = ["TCP", "UDP"]
    /// The first column that may be NODE (after COMMAND PID USER FD TYPE).
    static let firstNodeColumn = 5
    static let arrow = "->"
    static let headerFirstColumn = "COMMAND"

    public static func parse(_ output: String) -> [NetworkSocket] {
        output.components(separatedBy: .newlines).compactMap(socket)
    }

    static func socket(_ line: String) -> NetworkSocket? {
        let tokens = line.split(whereSeparator: \.isWhitespace).map(String.init)
        guard tokens.first != headerFirstColumn, tokens.count > firstNodeColumn + 1,
              let node = tokens.indices.dropFirst(firstNodeColumn).first(where: { protocols.contains(tokens[$0]) }),
              node + 1 < tokens.count
        else { return nil }
        let name = tokens[(node + 1)...].joined(separator: " ")
        var addresses = name
        var state: String?
        if let open = name.range(of: " ("), name.hasSuffix(")") {
            addresses = String(name[..<open.lowerBound])
            state = String(name[open.upperBound...].dropLast())
        }
        let parts = addresses.components(separatedBy: arrow)
        let remote = parts.count > 1 ? parts.dropFirst().joined(separator: arrow) : nil
        return NetworkSocket(proto: tokens[node], local: parts[0], remote: remote, state: state)
    }
}
