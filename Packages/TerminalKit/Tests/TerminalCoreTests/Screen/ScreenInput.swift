/// Byte builders for screen fixtures.
enum ScreenInput {
    static let cr: [UInt8] = [0x0D]
    static let lf: [UInt8] = [0x0A]
    static let crlf: [UInt8] = cr + lf
    static let bs: [UInt8] = [0x08]
    static let ht: [UInt8] = [0x09]
    static let so: [UInt8] = [0x0E]
    static let si: [UInt8] = [0x0F]

    static func text(_ string: String) -> [UInt8] {
        FixtureBytes.text(string)
    }

    /// `ESC [` + `body` (parameters and final, e.g. `"3;5H"`).
    static func csi(_ body: String) -> [UInt8] {
        FixtureBytes.csi + FixtureBytes.text(body)
    }

    /// `ESC` + `body` (intermediates and final, e.g. `"(0"`).
    static func esc(_ body: String) -> [UInt8] {
        FixtureBytes.esc + FixtureBytes.text(body)
    }

    /// Rows `1`, `2`, … `count` (one character each, CR LF between), leaving the cursor after the last one.
    static func numberedRows(_ count: Int) -> [UInt8] {
        Array((1 ... count).map { text(String($0)) }.joined(separator: crlf))
    }
}
