import Foundation

/// ASCII case folding without Foundation, for the hot paths of find and URL detection (brief T12).
extension Unicode.Scalar {
    private static let asciiCaseOffset: UInt8 = 0x20

    /// The lowercase letter for `A`…`Z`; any other scalar unchanged.
    var asciiLowercased: Unicode.Scalar {
        ("A" ... "Z").contains(self) ? Unicode.Scalar(UInt8(value) + Self.asciiCaseOffset) : self
    }
}
