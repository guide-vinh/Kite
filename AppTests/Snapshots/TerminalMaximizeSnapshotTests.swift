import AppKit
import CoreKit
@testable import Kite
import SwiftUI
import Testing

/// Opt-in visual evidence (`KITE_SNAPSHOT_DIR`), brief 42 A: the real project window (`TerminalFirstWindow`: the
/// neutral project "lumen-notes" with the project rail, one editor tab open and two terminal tabs showing sample
/// output in real Kite terminal views), normal and with the terminal maximized, light and dark, Medium and Extra Large
/// text, English and Vietnamese, at the window's minimum width and 1600 pt wide:
/// `max-<normal|maximized>-<min|1600>-<size>-<en|vi>-<light|dark>.png`. The language reaches the views as the other
/// suites set it (`\.locale`). Kite Sky. Maximized, the rail stays, drawn collapsed (MAX-rail). Step 42 verify
/// finding 5: maximized with a bell in the window's other project "maple-web", English, minimum width: since MAX-rail
/// its rail tile shows the bell badge and the header has no bell button: `max-bell-<size>-<light|dark>.png`.
@MainActor
@Suite(.tags(.rendering), .runsRendering)
struct TerminalMaximizeSnapshotTests {
    /// The wide window (brief 42 A: "a wide window (e.g. 1600 pt)").
    static let wideWidth: CGFloat = 1600
    static let sizes: [UITextSize] = [.medium, .extraLarge]
    static let languages = ["en", "vi"]

    enum Width: String, CaseIterable, Sendable {
        case minimum = "min"
        case wide = "1600"
    }

    @Test(.enabled(if: SnapshotRenderer.isEnabled), arguments: [false, true], Width.allCases)
    func projectWindow(maximized: Bool, width: Width) async throws {
        let directory = try #require(try SnapshotRenderer.outputDirectory())
        let matrix = RenderMatrix(suite: Self.self)
        for size in matrix.sizes(Self.sizes) {
            let matrix = matrix.with(size: size, in: Self.sizes)
            for language in matrix.languages(Self.languages) {
                let matrix = matrix.with(language: language, in: Self.languages)
                for (appearanceName, appearance) in matrix.appearances() {
                    let state = maximized ? "maximized" : "normal"
                    let name = "max-\(state)-\(width.rawValue)-\(size.rawValue)-\(language)"
                    let opened = await TerminalFirstWindow.open(
                        size: size, language: language, appearance: appearance,
                        width: width == .wide ? .fixed(Self.wideWidth) : .minimum
                    )
                    if maximized {
                        opened.workspace.toggleTerminalMaximized()
                        #expect(opened.workspace.toolWindows.isTerminalMaximized)
                    }
                    try await opened.render(name: name, appearance: appearanceName, in: directory)
                }
            }
        }
    }

    @Test(.enabled(if: SnapshotRenderer.isEnabled))
    func maximizedWithABellInAnotherProject() async throws {
        let directory = try #require(try SnapshotRenderer.outputDirectory())
        let other = ProjectRailFixture.others[0]
        let matrix = RenderMatrix(suite: Self.self)
        for size in matrix.sizes(Self.sizes) {
            for (appearanceName, appearance) in matrix.with(size: size, in: Self.sizes).appearances() {
                let jump = TerminalBellJump(project: other, projectName: other.lastPathComponent) {}
                let opened = await TerminalFirstWindow.open(
                    size: size, language: "en", appearance: appearance, width: .minimum, bellJump: jump
                )
                opened.workspace.toggleTerminalMaximized()
                #expect(opened.workspace.toolWindows.isTerminalMaximized)
                try await opened.render(name: "max-bell-\(size.rawValue)", appearance: appearanceName, in: directory)
            }
        }
    }
}
