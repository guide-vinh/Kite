/// Finds e-mail-like addresses (`local@domain.tld`) in raw bytes, for the fixture privacy test and the live-recording
/// scrubber.
enum MailAddressScanner {
    private static let at = UInt8(ascii: "@")
    private static let dot = UInt8(ascii: ".")
    private static let localExtras = Set("._%+-".utf8)
    private static let domainExtras = Set(".-".utf8)

    /// The domain of every address: a non-empty local part before `@` and a domain with a dot after it.
    static func domains(in bytes: [UInt8]) -> [String] {
        ranges(in: bytes).map { range in
            let domain = bytes[range].drop { $0 != at }.dropFirst()
            return String(decoding: domain, as: UTF8.self)
        }
    }

    /// The byte range of every address (local part, `@` and domain without trailing dots), in stream order.
    static func ranges(in bytes: [UInt8]) -> [Range<Int>] {
        var ranges: [Range<Int>] = []
        for index in bytes.indices where bytes[index] == at {
            var localStart = index
            while localStart > 0, isLocal(bytes[localStart - 1]) {
                localStart -= 1
            }
            var domainEnd = index + 1
            while domainEnd < bytes.count, isDomain(bytes[domainEnd]) {
                domainEnd += 1
            }
            while domainEnd > index + 1, bytes[domainEnd - 1] == dot {
                domainEnd -= 1
            }
            if localStart < index, bytes[(index + 1) ..< domainEnd].contains(dot) {
                ranges.append(localStart ..< domainEnd)
            }
        }
        return ranges
    }

    private static func isAlphanumeric(_ byte: UInt8) -> Bool {
        (UInt8(ascii: "a") ... UInt8(ascii: "z")).contains(byte)
            || (UInt8(ascii: "A") ... UInt8(ascii: "Z")).contains(byte)
            || (UInt8(ascii: "0") ... UInt8(ascii: "9")).contains(byte)
    }

    private static func isLocal(_ byte: UInt8) -> Bool {
        isAlphanumeric(byte) || localExtras.contains(byte)
    }

    private static func isDomain(_ byte: UInt8) -> Bool {
        isAlphanumeric(byte) || domainExtras.contains(byte)
    }
}
