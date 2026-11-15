import AppKit
@testable import Kite
import Testing

/// UX2-01: the terminal's width, measured as the real SwiftTerm grid's columns (`TerminalFirstWindow`: the project
/// rail, the sidebar at its default width, the default terminal font). Before the fix the minimum window gave 37
/// columns at Medium (68 with the sidebar hidden) and 50 at Extra Large (94).
@MainActor
@Suite(.serialized)
struct TerminalMinimumWindowColumnsTests {
    /// The columns at the minimum window: with the sidebar shown it gives way to its minimum (53 at Medium, 71 at
    /// Extra Large); hidden, the terminal has nearly the whole window (79, 108).
    @Test(arguments: [
        (UITextSize.medium, true, 53), (.medium, false, 79), (.extraLarge, true, 71), (.extraLarge, false, 108),
    ])
    func theTerminalKeepsItsColumnsAtTheMinimumWindow(size: UITextSize, sidebar: Bool, columns: Int) async throws {
        let opened = await TerminalFirstWindow.open(size: size, language: "en", appearance: .darkAqua, width: .minimum)
        defer { opened.close() }
        if !sidebar {
            opened.workspace.toolWindows.hide(.files)
        }
        let measured = try await opened.settledTerminalColumns()
        #expect(!measured.isEmpty)
        #expect(measured.allSatisfy { $0 >= columns }, "\(size) sidebar \(sidebar): \(measured)")
    }

    /// From a window as wide as the rail, the default sidebar and `Layout.mainAreaTerminalWidth`, the terminal has 80
    /// columns at Medium; and in a narrower one the sidebar gives way to its minimum before the terminal drops below.
    @Test func theTerminalWidthHoldsEightyColumnsAndTheSidebarGivesWay() async throws {
        let rail = Layout.projectRailWidth.base
        let wide = rail + CGFloat(Layout.sidebarDefaultWidth + Layout.mainAreaTerminalWidth)
        let opened = await TerminalFirstWindow.open(
            size: .medium, language: "en", appearance: .darkAqua, width: .fixed(wide)
        )
        let measured = try await opened.settledTerminalColumns()
        opened.close()
        #expect(measured.allSatisfy { $0 >= 80 }, "\(measured)")
        let narrower = wide - CGFloat(Layout.sidebarDefaultWidth - Layout.sidebarMinWidth)
        let squeezed = await TerminalFirstWindow.open(
            size: .medium, language: "en", appearance: .darkAqua, width: .fixed(narrower)
        )
        let kept = try await squeezed.settledTerminalColumns()
        squeezed.close()
        #expect(kept.allSatisfy { $0 >= 80 }, "the sidebar gave way: \(kept)")
    }
}
