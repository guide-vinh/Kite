import AppKit
@testable import Kite
import Testing

/// UX2-01: the terminal's width, measured as the real terminal grid's columns, on each engine (TE-MIG-03;
/// `TerminalFirstWindow`: the project rail, the sidebar at its default width, the default terminal font). Before the
/// fix the minimum window gave 37 columns at Medium (68 with the sidebar hidden) and 50 at Extra Large (94).
@MainActor
@Suite(.tags(.rendering), .runsRendering, .serialized)
struct TerminalMinimumWindowColumnsTests {
    private nonisolated static let cases: [(UITextSize, Bool, Int)] = [
        (.medium, true, 50), (.medium, false, 79), (.extraLarge, true, 70), (.extraLarge, false, 108),
    ]

    /// The columns at the minimum window: with the sidebar shown it gives way to its minimum (50 at Medium, 70 at
    /// Extra Large; 53 and 71 before the collapsed rail took the traffic lights' width, RAILCENTER); hidden, the
    /// terminal has nearly the whole window (79, 108).
    @Test(arguments: TerminalEngineChoice.allCases, cases)
    func theTerminalKeepsItsColumnsAtTheMinimumWindow(
        engine: TerminalEngineChoice, layout: (UITextSize, Bool, Int)
    ) async throws {
        let (size, sidebar, columns) = layout
        let opened = await TerminalFirstWindow.open(
            size: size, language: "en", appearance: .darkAqua, width: .minimum, engine: engine
        )
        defer { opened.close() }
        if !sidebar {
            opened.workspace.toolWindows.hide(.files)
        }
        let measured = try await opened.settledTerminalColumns()
        #expect(!measured.isEmpty)
        #expect(measured.allSatisfy { $0 >= columns }, "\(engine) \(size) sidebar \(sidebar): \(measured)")
    }

    /// From a window as wide as the rail, the default sidebar and `Layout.mainAreaTerminalWidth`, the terminal has 80
    /// columns at Medium; and in a narrower one the sidebar gives way to its minimum before the terminal drops below.
    @Test(arguments: TerminalEngineChoice.allCases)
    func theTerminalWidthHoldsEightyColumnsAndTheSidebarGivesWay(engine: TerminalEngineChoice) async throws {
        let rail = Layout.projectRailCollapsedWidth(at: .medium)
        let wide = rail + CGFloat(Layout.sidebarDefaultWidth + Layout.mainAreaTerminalWidth)
        let opened = await TerminalFirstWindow.open(
            size: .medium, language: "en", appearance: .darkAqua, width: .fixed(wide), engine: engine
        )
        let measured = try await opened.settledTerminalColumns()
        opened.close()
        #expect(!measured.isEmpty)
        #expect(measured.allSatisfy { $0 >= 80 }, "\(engine): \(measured)")
        let narrower = wide - CGFloat(Layout.sidebarDefaultWidth - Layout.sidebarMinWidth)
        let squeezed = await TerminalFirstWindow.open(
            size: .medium, language: "en", appearance: .darkAqua, width: .fixed(narrower), engine: engine
        )
        let kept = try await squeezed.settledTerminalColumns()
        squeezed.close()
        #expect(!kept.isEmpty)
        #expect(kept.allSatisfy { $0 >= 80 }, "\(engine): the sidebar gave way: \(kept)")
    }
}
