import CoreKit
import Foundation

/// A parsed hunk header `@@ -a[,b] +c[,d] @@[ heading]` (a missing count means 1).
struct DiffHunkHeader: Equatable {
    typealias Bytes = ArraySlice<UInt8>

    static let prefix = Array("@@ ".utf8)
    static let oldMarker = Array("@@ -".utf8)
    static let newMarker = Array(" +".utf8)
    static let closingMarker = Array(" @@".utf8)
    static let countSeparator = UInt8(ascii: ",")
    static let headingSeparator = UInt8(ascii: " ")
    static let decimalDigits = UInt8(ascii: "0") ... UInt8(ascii: "9")
    /// Git omits the count when it is 1.
    static let implicitCount = 1

    let oldStart: Int
    let oldCount: Int
    let newStart: Int
    let newCount: Int
    let heading: String

    init(_ line: Bytes) throws(GitError) {
        var rest = try Self.consume(Self.oldMarker, from: line)
        (oldStart, oldCount, rest) = try Self.range(rest)
        rest = try Self.consume(Self.newMarker, from: rest)
        (newStart, newCount, rest) = try Self.range(rest)
        rest = try Self.consume(Self.closingMarker, from: rest)
        if rest.isEmpty {
            heading = ""
        } else {
            heading = try String(decoding: Self.consume([Self.headingSeparator], from: rest), as: UTF8.self)
        }
    }

    private static func consume(_ marker: [UInt8], from bytes: Bytes) throws(GitError) -> Bytes {
        guard bytes.starts(with: marker) else { throw .parseFailed(detail: "hunk header") }
        return bytes.dropFirst(marker.count)
    }

    /// `<start>[,<count>]` and the bytes after it.
    private static func range(_ bytes: Bytes) throws(GitError) -> (Int, Int, Bytes) {
        let (start, afterStart) = try number(bytes)
        guard afterStart.first == countSeparator else { return (start, implicitCount, afterStart) }
        let (count, afterCount) = try number(afterStart.dropFirst())
        return (start, count, afterCount)
    }

    private static func number(_ bytes: Bytes) throws(GitError) -> (Int, Bytes) {
        let digits = bytes.prefix(while: decimalDigits.contains)
        guard !digits.isEmpty, let text = String(bytes: digits, encoding: .utf8), let value = Int(text) else {
            throw .parseFailed(detail: "hunk header number")
        }
        return (value, bytes.dropFirst(digits.count))
    }
}
