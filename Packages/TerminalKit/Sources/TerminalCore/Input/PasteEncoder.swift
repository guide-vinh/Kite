import Foundation

/// Encodes pasted text (TE-IN-11): line ends become CR, control characters that could act on the shell are removed,
/// and with bracketed paste (mode 2004) the text is wrapped in `CSI 200 ~` … `CSI 201 ~`.
public enum PasteEncoder {
    /// `CSI 200 ~` parameter: start of a bracketed paste.
    private static let bracketStart = 200
    /// `CSI 201 ~` parameter: end of a bracketed paste.
    private static let bracketEnd = 201
    /// C0 controls U+0000–U+001F (HT and CR are kept).
    private static let c0Range: ClosedRange<UInt32> = 0x00 ... 0x1F
    /// C1 controls U+0080–U+009F, including the 8-bit CSI U+009B.
    private static let c1Range: ClosedRange<UInt32> = 0x80 ... 0x9F
    private static let carriageReturn = Unicode.Scalar(InputByte.carriageReturn)
    private static let lineFeed = Unicode.Scalar(InputByte.lineFeed)
    private static let tab = Unicode.Scalar(InputByte.tab)
    private static let delete = Unicode.Scalar(InputByte.delete)

    public static func encode(_ text: String, bracketed: Bool) -> [UInt8] {
        let cleaned = Array(String(clean(text)).utf8)
        guard bracketed else {
            return cleaned
        }
        return marker(bracketStart) + cleaned + marker(bracketEnd)
    }

    /// CR LF → CR, then LF → CR, then every C0 control except HT/CR, DEL and every C1 control removed.
    private static func clean(_ text: String) -> String.UnicodeScalarView {
        var result = String.UnicodeScalarView()
        var previousWasCarriageReturn = false
        for scalar in text.unicodeScalars {
            defer { previousWasCarriageReturn = scalar == carriageReturn }
            if scalar == lineFeed {
                if !previousWasCarriageReturn {
                    result.append(carriageReturn)
                }
                continue
            }
            if isKept(scalar) {
                result.append(scalar)
            }
        }
        return result
    }

    private static func isKept(_ scalar: Unicode.Scalar) -> Bool {
        if scalar == tab || scalar == carriageReturn {
            return true
        }
        return !c0Range.contains(scalar.value) && scalar != delete && !c1Range.contains(scalar.value)
    }

    private static func marker(_ number: Int) -> [UInt8] {
        InputByte.csi + Array(String(number).utf8) + [InputByte.tilde]
    }
}
