import Foundation

/// Builds `git status --porcelain=v2 -z --branch` output in test code.
enum PorcelainFixture {
    static let oid = "1f0c3a5e9b2d4c6e8f0a1b2c3d4e5f60718293a4"
    static let otherOid = "a4938271605f4e3d2c1b0a8f6e4c2d9b5e3a0c1f"
    static let zeroOid = "0000000000000000000000000000000000000000"
    /// Headers of a repo on `main` with one commit and no upstream.
    static let mainHeaders = ["# branch.oid \(oid)", "# branch.head main"]

    /// Joins entries with NUL and appends the trailing NUL, exactly like `-z` output.
    static func data(_ entries: [String]) -> Data {
        Data(entries.map { $0 + "\0" }.joined().utf8)
    }

    /// Raw-byte variant of `data(_:)`, for entries that are not valid UTF-8.
    static func data(bytes entries: [[UInt8]]) -> Data {
        Data(entries.flatMap { $0 + [0] })
    }

    /// The UTF-8 bytes of `prefix` followed by the raw `path` bytes: one entry whose last field is the path.
    static func entry(_ prefix: String, path: [UInt8]) -> [UInt8] {
        Array(prefix.utf8) + path
    }

    /// `1` record with regular-file modes and the given `XY` and `<sub>` fields.
    static func ordinary(_ xy: String, _ path: String, sub: String = "N...") -> String {
        "1 \(xy) \(sub) 100644 100644 100644 \(oid) \(otherOid) \(path)"
    }

    /// `2` record; the original path is the separate entry that follows it.
    static func renamed(_ xy: String, score: String, _ path: String) -> String {
        "2 \(xy) N... 100644 100644 100644 \(oid) \(oid) \(score) \(path)"
    }

    /// `u` record with stage 1/2/3 modes and oids.
    static func unmerged(_ xy: String, _ path: String) -> String {
        "u \(xy) N... 100644 100644 100644 100644 \(oid) \(otherOid) \(zeroOid) \(path)"
    }
}
