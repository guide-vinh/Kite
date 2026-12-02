@testable import TerminalCore
import Testing

/// `UnicodeWidthBlocks` (RESTOREPERF): the block summary gives every scalar the width the tables give.
struct UnicodeWidthBlocksTests {
    @Test func everyScalarOfThePlaneHasTheTablesWidth() {
        var mismatches: [UInt32] = []
        var value: UInt32 = 0
        while value < UnicodeWidthBlocks.planeEnd {
            if let scalar = Unicode.Scalar(value), !UnicodeWidth.isPrintableASCII(value),
               UnicodeWidth.width(of: scalar) != UnicodeWidth.tableWidth(of: value)
            {
                mismatches.append(value)
            }
            value += 1
        }
        #expect(mismatches.isEmpty, "first mismatches: \(mismatches.prefix(5))")
    }

    @Test func blocksOfOneWidthAreSummarisedAndMixedOnesAreNot() {
        let block = { (value: UInt32) in UnicodeWidthBlocks.widths[Int(value >> UnicodeWidthBlocks.blockShift)] }
        #expect(block(0x1EBF) == UInt8(UnicodeWidth.narrow), "Latin Extended Additional (Vietnamese)")
        #expect(block(0x65E5) == UInt8(UnicodeWidth.wide), "CJK Unified Ideographs")
        #expect(block(0xAC00) == UInt8(UnicodeWidth.wide), "Hangul syllables")
        #expect(block(0x0301) == UnicodeWidthBlocks.mixed, "combining marks next to letters")
        #expect(UnicodeWidthBlocks.widths.count == Int(UnicodeWidthBlocks.planeEnd >> UnicodeWidthBlocks.blockShift))
    }
}
