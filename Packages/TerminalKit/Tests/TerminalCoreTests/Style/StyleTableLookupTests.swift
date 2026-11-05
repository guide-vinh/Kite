@testable import TerminalCore
import Testing

/// Round B1 of brief T17: `TerminalStyleTable.id(for:)` finds or adds a style with one dictionary access. A style
/// refused because the table is full must leave no entry behind.
struct StyleTableLookupTests {
    private static let red = TerminalStyle(foreground: .indexed(1))
    private static let blue = TerminalStyle(foreground: .indexed(4))
    private static let green = TerminalStyle(foreground: .indexed(2))

    @Test func knownStylesKeepTheirIDsAndNewOnesGetTheNext() {
        var table = TerminalStyleTable(maxCount: 4)
        #expect(table.id(for: .default) == TerminalCell.defaultStyleID)
        #expect(table.id(for: Self.red) == 1)
        #expect(table.id(for: Self.blue) == 2)
        #expect(table.id(for: Self.red) == 1)
        #expect(table.id(for: Self.blue) == 2)
        #expect(table.count == 3)
        #expect(table.style(for: 2) == Self.blue)
    }

    @Test func aRefusedStyleLeavesNoEntry() {
        var table = TerminalStyleTable(maxCount: 2)
        #expect(table.id(for: Self.red) == 1)
        #expect(table.id(for: Self.blue) == nil)
        #expect(table.id(for: Self.blue) == nil)
        #expect(table.count == 2)
        #expect(table.ids.count == table.count)
        // Compaction drops red; blue then fits, as id 1, and green and red are refused without leaving entries.
        _ = table.compact(keeping: [true, false])
        #expect(table.id(for: Self.blue) == 1)
        #expect(table.style(for: 1) == Self.blue)
        #expect(table.id(for: Self.green) == nil)
        #expect(table.id(for: Self.red) == nil)
        #expect(table.count == 2)
        #expect(table.ids.count == table.count)
    }
}
