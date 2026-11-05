import Darwin

/// The host names that count as this Mac in an OSC 7 `file://<host>/<path>` report (besides `""` and `localhost`,
/// which TerminalCore always accepts): the name `gethostname` returns, which is what shells put there, and its first
/// label. Read from the system at runtime; no name is hardcoded and nothing is resolved over the network.
enum KiteLocalHostNames {
    /// The label separator in a host name.
    private static let labelSeparator: Character = "."

    static func current() -> [String] {
        var buffer = [CChar](repeating: 0, count: Int(MAXHOSTNAMELEN) + 1)
        guard gethostname(&buffer, buffer.count - 1) == 0 else {
            return []
        }
        let bytes = buffer.prefix { $0 != 0 }.map { UInt8(bitPattern: $0) }
        let name = String(decoding: bytes, as: UTF8.self)
        guard !name.isEmpty else {
            return []
        }
        let shortName = name.split(separator: labelSeparator).first.map(String.init) ?? name
        return shortName == name ? [name] : [name, shortName]
    }
}
