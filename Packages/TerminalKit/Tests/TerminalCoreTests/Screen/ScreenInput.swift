/// Byte builders for screen fixtures.
enum ScreenInput {
    static let cr: [UInt8] = [0x0D]
    static let lf: [UInt8] = [0x0A]
    static let crlf: [UInt8] = cr + lf
    static let bs: [UInt8] = [0x08]
    static let ht: [UInt8] = [0x09]

    static func text(_ string: String) -> [UInt8] {
        FixtureBytes.text(string)
    }

    /// `ESC [` + `body` (parameters and final, e.g. `"3;5H"`).
    static func csi(_ body: String) -> [UInt8] {
        FixtureBytes.csi + FixtureBytes.text(body)
    }
}
