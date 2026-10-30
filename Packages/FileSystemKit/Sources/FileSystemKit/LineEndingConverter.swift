import CoreKit

/// Detects line endings and converts between a file's line endings and `\n` (pure).
///
/// Text with one kind of line ending is normalized to `\n` on load and converted back on save. `mixed` text is
/// never converted, so untouched lines round-trip byte for byte.
enum LineEndingConverter {
    private static let lineFeed = UInt8(ascii: "\n")
    private static let carriageReturn = UInt8(ascii: "\r")

    static func detect(in text: String) -> LineEnding {
        var found = Set<LineEnding>()
        var previousWasCarriageReturn = false
        for byte in text.utf8 {
            if byte == lineFeed {
                found.insert(previousWasCarriageReturn ? .crlf : .lf)
            } else if previousWasCarriageReturn {
                found.insert(.cr)
            }
            previousWasCarriageReturn = byte == carriageReturn
        }
        if previousWasCarriageReturn {
            found.insert(.cr)
        }
        if found.count > 1 {
            return .mixed
        }
        return found.first ?? .lf
    }

    /// `text` with `ending` line breaks replaced by `\n`; `lf` and `mixed` text is returned unchanged.
    static func normalize(_ text: String, from ending: LineEnding) -> String {
        switch ending {
        case .lf, .mixed:
            return text
        case .crlf:
            var bytes: [UInt8] = []
            bytes.reserveCapacity(text.utf8.count)
            var pendingCarriageReturn = false
            for byte in text.utf8 {
                if pendingCarriageReturn, byte != lineFeed {
                    bytes.append(carriageReturn)
                }
                pendingCarriageReturn = byte == carriageReturn
                if !pendingCarriageReturn {
                    bytes.append(byte)
                }
            }
            if pendingCarriageReturn {
                bytes.append(carriageReturn)
            }
            return String(decoding: bytes, as: UTF8.self)
        case .cr:
            return String(decoding: text.utf8.map { $0 == carriageReturn ? lineFeed : $0 }, as: UTF8.self)
        }
    }

    /// `text` (`\n` line breaks) converted to `ending`; `lf` and `mixed` text is returned unchanged.
    static func denormalize(_ text: String, to ending: LineEnding) -> String {
        switch ending {
        case .lf, .mixed:
            return text
        case .crlf:
            var bytes: [UInt8] = []
            bytes.reserveCapacity(text.utf8.count)
            for byte in text.utf8 {
                if byte == lineFeed {
                    bytes.append(carriageReturn)
                }
                bytes.append(byte)
            }
            return String(decoding: bytes, as: UTF8.self)
        case .cr:
            return String(decoding: text.utf8.map { $0 == lineFeed ? carriageReturn : $0 }, as: UTF8.self)
        }
    }
}
