import AppKit
@testable import Kite
import Testing

/// Opt-in visual evidence (`KITE_SNAPSHOT_DIR`), brief 42 B "easier to read": the real project window
/// (`TerminalFirstWindow`, terminal sample output in real Kite terminal views) in a tall 1200 × 1100 window with the
/// terminal at its tallest (no 600 pt cap: the main area at its minimum), and in a 1200 × 720 window with the terminal
/// zoomed two steps by View > Bigger with the terminal focused while the editor keeps its size; light and dark, Medium
/// and Extra Large text, English and Vietnamese: `read-<tallest|zoomed>-<size>-<en|vi>-<light|dark>.png`. Kite Sky.
@MainActor
@Suite(.tags(.rendering), .runsRendering)
struct TerminalReadingSnapshotTests {
    static let windowWidth: CGFloat = 1200
    static let tallHeight: CGFloat = 1100
    /// Far taller than the tall window: the panel shows at its tallest (clamped by the split view, not stored).
    static let storedTallestHeight: Double = 5000
    /// View > Bigger presses with the terminal focused.
    static let zoomSteps = 2

    enum Case: String, CaseIterable, Sendable {
        case tallest
        case zoomed
    }

    @Test(.enabled(if: SnapshotRenderer.isEnabled), arguments: Case.allCases)
    func projectWindow(_ variant: Case) async throws {
        let directory = try #require(try SnapshotRenderer.outputDirectory())
        let sizes = TerminalMaximizeSnapshotTests.sizes
        let languages = TerminalMaximizeSnapshotTests.languages
        let matrix = RenderMatrix(suite: Self.self)
        for size in matrix.sizes(sizes) {
            let matrix = matrix.with(size: size, in: sizes)
            for language in matrix.languages(languages) {
                let matrix = matrix.with(language: language, in: languages)
                for (appearanceName, appearance) in matrix.appearances() {
                    let opened = await TerminalFirstWindow.open(
                        size: size, language: language, appearance: appearance, width: .fixed(Self.windowWidth),
                        height: variant == .tallest ? Self.tallHeight : Layout.windowDefaultHeight,
                        storedPanelHeight: variant == .tallest ? Self.storedTallestHeight : nil
                    )
                    if variant == .zoomed {
                        zoomTerminal(opened.workspace)
                    }
                    try await opened.render(
                        name: "read-\(variant.rawValue)-\(size.rawValue)-\(language)", appearance: appearanceName,
                        in: directory
                    )
                }
            }
        }
    }

    /// The terminal reports focus, and Bigger runs for that focus (as `ViewCommands` does) `zoomSteps` times.
    private func zoomTerminal(_ workspace: WorkspaceViewModel) {
        if let tab = workspace.terminal.selectedTabID {
            workspace.terminal.updateFocus(tabID: tab, isFocused: true)
        }
        let appearance = workspace.terminal.appearance
        for _ in 0 ..< Self.zoomSteps {
            appearance.makeCodeFontBigger(for: CodeFontZoomTarget(focusIn: workspace))
        }
        #expect(appearance.terminalFontSize
            == Layout.terminalDefaultFontSize + Double(Self.zoomSteps) * Limits.codeFontZoomStep)
        #expect(appearance.editorFontSize == Layout.editorDefaultFontSize)
    }
}
