import CoreKit
import Foundation

/// An index entry prepared for fuzzy matching: its path as case-folded UTF-16 units plus the position bonus of each
/// unit. Built once when the entry is indexed, so a keystroke only compares integers.
///
/// Matching uses the path in Unicode NFC (file names from the file system are often decomposed, typed queries are
/// composed) with diacritics removed (`unaccented`, AUDIT3 SE6: "viet" finds "Việt Nam.txt"), case-folded. For an
/// ASCII path the matched units are the path's own; otherwise `sourceRanges` maps each matched unit back to the
/// UTF-16 range of its character in `entry.relativePath`, so a highlight covers the whole accented character.
public struct FuzzyCandidate: Sendable, Equatable {
    public let entry: IndexedEntry
    /// The unaccented NFC path's UTF-16 units, each folded to lowercase (a unit whose lowercase is longer is kept).
    let folded: [UInt16]
    /// Per unit: the start-of-word bonus (`FuzzyScoring`) plus the basename bonus when in the last component.
    let positionBonus: [Int32]
    /// Per unit of `folded`: the UTF-16 range in `entry.relativePath` it came from; `nil` when they are identical.
    let sourceRanges: [Range<Int>]?

    private static let slash = UInt16(UInt8(ascii: "/"))
    private static let wordSeparators: Set<UInt16> = Set("_-. ".utf16)

    public init(entry: IndexedEntry) {
        self.entry = entry
        let path = entry.relativePath
        if path.utf8.allSatisfy({ $0 < 0x80 }) {
            let units = Array(path.utf16)
            folded = units.map(Self.fold)
            positionBonus = Self.bonuses(units)
            sourceRanges = nil
            return
        }
        var units: [UInt16] = []
        var ranges: [Range<Int>] = []
        var offset = 0
        for character in path {
            let length = character.utf16.count
            for unit in Self.unaccented(String(character)).utf16 {
                units.append(unit)
                ranges.append(offset ..< offset + length)
            }
            offset += length
        }
        folded = units.map(Self.fold)
        positionBonus = Self.bonuses(units)
        sourceRanges = ranges
    }

    /// The query in the same form as `folded`: unaccented NFC, folded, whitespace removed.
    static func foldedQuery(_ query: String) -> [UInt16] {
        unaccented(query).unicodeScalars
            .filter { !$0.properties.isWhitespace }
            .flatMap { String($0).utf16 }
            .map(fold)
    }

    /// UTF-16 offsets into `entry.relativePath` of the matched units of `folded` (ascending, each once).
    func sourceOffsets(_ matched: [Int]) -> [Int] {
        guard let sourceRanges else { return matched }
        return Array(Set(matched.flatMap { sourceRanges[$0] })).sorted()
    }

    /// `text` without diacritics, precomposed or combining ("ệ" and "e\u{0323}\u{0302}" both become "e"), in NFC.
    /// Case is kept for the camel-hump bonus; `fold` lowercases each unit after.
    static func unaccented(_ text: String) -> String {
        text.folding(options: .diacriticInsensitive, locale: nil).precomposedStringWithCanonicalMapping
    }

    /// Lowercases one UTF-16 unit when its lowercase form is also one unit; otherwise keeps it.
    static func fold(_ unit: UInt16) -> UInt16 {
        if unit < 0x80 {
            let isUpper = unit >= UInt16(UInt8(ascii: "A")) && unit <= UInt16(UInt8(ascii: "Z"))
            return isUpper ? unit | 0x20 : unit
        }
        guard let scalar = Unicode.Scalar(unit) else { return unit }
        let lower = String(scalar).lowercased().utf16
        guard lower.count == 1, let first = lower.first else { return unit }
        return first
    }

    private static func bonuses(_ units: [UInt16]) -> [Int32] {
        let basenameStart = (units.lastIndex(of: slash) ?? -1) + 1
        var result = [Int32](repeating: 0, count: units.count)
        for index in units.indices {
            var bonus = startBonus(units, at: index)
            if index >= basenameStart {
                bonus += FuzzyScoring.basenameBonus
            }
            result[index] = bonus
        }
        return result
    }

    private static func startBonus(_ units: [UInt16], at index: Int) -> Int32 {
        guard index > 0 else { return FuzzyScoring.pathStartBonus }
        let previous = units[index - 1]
        if previous == slash {
            return FuzzyScoring.pathStartBonus
        }
        if wordSeparators.contains(previous) {
            return FuzzyScoring.wordStartBonus
        }
        if isLower(previous), isUpper(units[index]) {
            return FuzzyScoring.camelHumpBonus
        }
        return 0
    }

    private static func isUpper(_ unit: UInt16) -> Bool {
        if unit < 0x80 {
            return unit >= UInt16(UInt8(ascii: "A")) && unit <= UInt16(UInt8(ascii: "Z"))
        }
        guard let scalar = Unicode.Scalar(unit) else { return false }
        return scalar.properties.isUppercase
    }

    /// Lowercase letters and digits (a digit before an uppercase letter also starts a hump: `utf8String`).
    private static func isLower(_ unit: UInt16) -> Bool {
        if unit < 0x80 {
            let isLetter = unit >= UInt16(UInt8(ascii: "a")) && unit <= UInt16(UInt8(ascii: "z"))
            return isLetter || (unit >= UInt16(UInt8(ascii: "0")) && unit <= UInt16(UInt8(ascii: "9")))
        }
        guard let scalar = Unicode.Scalar(unit) else { return false }
        return scalar.properties.isLowercase || scalar.properties.numericType != nil
    }
}
