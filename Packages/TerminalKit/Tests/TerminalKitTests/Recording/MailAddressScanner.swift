/// Finds e-mail-like addresses (`local@domain.tld`) in raw bytes, for the fixture privacy test.
enum MailAddressScanner {
    private static let at = UInt8(ascii: "@")
    private static let dot = UInt8(ascii: ".")
    private static let localExtras = Set("._%+-".utf8)
    private static let domainExtras = Set(".-".utf8)

    /// The domain of every address: a non-empty local part before `@` and a domain with a dot after it.
    static func domains(in bytes: [UInt8]) -> [String] {
        var domains: [String] = []
        for index in bytes.indices where bytes[index] == at {
            var localStart = index
            while localStart > 0, isLocal(bytes[localStart - 1]) {
                localStart -= 1
            }
            var domainEnd = index + 1
            while domainEnd < bytes.count, isDomain(bytes[domainEnd]) {
                domainEnd += 1
            }
            var domain = Array(bytes[(index + 1) ..< domainEnd])
            while domain.last == dot {
                domain.removeLast()
            }
            if localStart < index, domain.contains(dot) {
                domains.append(String(decoding: domain, as: UTF8.self))
            }
        }
        return domains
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
