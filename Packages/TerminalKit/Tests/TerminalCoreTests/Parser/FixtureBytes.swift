/// Building blocks for parser fixtures. Every byte stream in the parser tests is written by us from ECMA-48, the
/// DEC parser state diagram and Unicode ch. 3; none is copied from another project.
enum FixtureBytes {
    static let esc: [UInt8] = [0x1B]
    static let csi: [UInt8] = esc + text("[")
    static let osc: [UInt8] = esc + text("]")
    static let dcs: [UInt8] = esc + text("P")
    static let sos: [UInt8] = esc + text("X")
    static let pm: [UInt8] = esc + text("^")
    static let apc: [UInt8] = esc + text("_")
    static let st: [UInt8] = esc + text("\\")
    static let bel: [UInt8] = [0x07]
    static let lf: [UInt8] = [0x0A]
    static let can: [UInt8] = [0x18]
    static let sub: [UInt8] = [0x1A]
    static let del: [UInt8] = [0x7F]

    static func text(_ string: String) -> [UInt8] {
        Array(string.utf8)
    }

    static func repeated(_ string: String, count: Int) -> [UInt8] {
        text(String(repeating: string, count: count))
    }
}
