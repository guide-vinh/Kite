import AppKit
import CoreKit
@testable import Kite
import Testing

/// Opt-in visual evidence (`KITE_SNAPSHOT_DIR`), G4: a restored terminal tab with its Resume offer under the terminal,
/// in the real window at 1440 × 900. The reduced matrix makes Kite Sky Medium light and Extra Large dark (a targeted
/// render: `TerminalResumeSnapshotTests/offer()`). Files: `resume-offer-<theme>-<size>-<light|dark>.png`.
@MainActor
@Suite(.tags(.rendering), .runsRendering)
struct TerminalResumeSnapshotTests {
    private static let themes: [ThemeID] = [.kiteSky]
    private static let sizes: [UITextSize] = [.medium, .extraLarge]
    private static let offer = TerminalAgentResume(kind: .claude, sessionID: "0b6f2c1e-4a1d-4c3e-9a51-7d2f3e8b9c10")

    @Test(.enabled(if: SnapshotRenderer.isEnabled))
    func offer() async throws {
        let directory = try #require(try SnapshotRenderer.outputDirectory())
        let matrix = RenderMatrix(suite: Self.self)
        for theme in matrix.themes(Self.themes) {
            for size in matrix.sizes(Self.sizes) {
                for (name, appearance) in matrix.with(size: size, in: Self.sizes).appearances() {
                    let options = BranchSnapshotWindow.Options(theme: theme, size: size, appearance: appearance)
                    let window = try #require(await BranchSnapshotWindow(options))
                    let terminal = window.workspace.terminal
                    await SnapshotSessions.openTabs(SnapshotSessions.threeTabTitles.count, in: terminal)
                    let tab = try #require(terminal.tabs.first)
                    tab.resumeOffer = Self.offer
                    #expect(terminal.resumeOffer(ofTab: tab.id) == Self.offer)
                    let file = "resume-offer-\(theme.rawValue)-\(size.rawValue)"
                    try await SnapshotRenderer.render(window.window, name: file, appearance: name, in: directory)
                    await window.close()
                }
            }
        }
    }

    /// The exit bar beside it (G4 review: both bars' buttons share `BarButtonStyle`, the title grows with the text
    /// size). Files: `exit-bar-<theme>-<size>-<light|dark>.png`.
    @Test(.enabled(if: SnapshotRenderer.isEnabled))
    func exitBar() async throws {
        let directory = try #require(try SnapshotRenderer.outputDirectory())
        let matrix = RenderMatrix(suite: Self.self)
        for theme in matrix.themes(Self.themes) {
            for size in matrix.sizes(Self.sizes) {
                for (name, appearance) in matrix.with(size: size, in: Self.sizes).appearances() {
                    let options = BranchSnapshotWindow.Options(theme: theme, size: size, appearance: appearance)
                    let window = try #require(await BranchSnapshotWindow(options))
                    let terminal = window.workspace.terminal
                    await SnapshotSessions.openTabs(SnapshotSessions.threeTabTitles.count, in: terminal)
                    let tab = try #require(terminal.tabs.first)
                    (tab.session as? FakeTerminalSession)?.simulateExit(.exited(1))
                    #expect(tab.hasExited)
                    let file = "exit-bar-\(theme.rawValue)-\(size.rawValue)"
                    try await SnapshotRenderer.render(window.window, name: file, appearance: name, in: directory)
                    await window.close()
                }
            }
        }
    }
}
