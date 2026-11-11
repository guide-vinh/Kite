/// A session's shell integration nonce (brief 49 Peer 1): 128 random bits as lowercase hex. It signs the `E` marks
/// of that session's shell; it is never logged.
enum ShellIntegrationNonce {
    /// Random bits per nonce: 16 bytes.
    static let byteCount = 16
    private static let hexRadix = 16
    private static let hexDigitsPerByte = 2

    /// A fresh nonce from `generator` (production: `SystemRandomNumberGenerator`).
    static func make(using generator: inout some RandomNumberGenerator) -> String {
        var text = ""
        text.reserveCapacity(byteCount * hexDigitsPerByte)
        for _ in 0 ..< byteCount {
            let byte = UInt8.random(in: UInt8.min ... UInt8.max, using: &generator)
            let digits = String(byte, radix: hexRadix)
            text += String(repeating: "0", count: hexDigitsPerByte - digits.count) + digits
        }
        return text
    }
}
