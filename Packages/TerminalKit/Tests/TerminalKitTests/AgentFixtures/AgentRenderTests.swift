import AppKit
@testable import TerminalKit
import Testing

/// Step 50 X1b, A5: renders of agent screens through each engine's real view at 2×, Kite Sky light and dark, with
/// the monospaced system font and with Menlo, run only with `KITE_SNAPSHOT_DIR=<dir>`: the PNGs are written there
/// (`agent-<screen>-<engine>-<font>-<variant>@2x.png`) for a person to look at, and each run checks that the screen
/// drew. Nothing is compared with stored images. (Opt-in: in the full parallel `swift test` run, 32 more real views
/// made the real-shell foreground checks flaky; report x1b.)
/// - `claude`: the Claude-style transcript after 12 frames (welcome box, styled lines, three answers, live area).
/// - `text`: each `AgentTextFixture` sample in a box whose right border sits where the agent puts it (the padding
///   assumes `agentWidth`), so a width mismatch shows as a border out of line.
@MainActor
@Suite(.tags(.rendering), .runsRendering)
struct AgentRenderTests {
    enum Screen: String, CaseIterable, Sendable {
        case claude
        case text
    }

    static let claudeFrames = 12
    static let textBoxWidth = 30
    static let minimumInkFraction = 0.01

    struct Case: Sendable, CustomTestStringConvertible {
        let kind: AgentEngineKind
        let font: AgentGlyphTests.FontChoice
        let variant: KiteSkyTheme.Variant
        let screen: Screen

        var name: String {
            "agent-\(screen.rawValue)-\(kind.rawValue)-\(font.rawValue)-\(variant.rawValue)@2x"
        }

        var testDescription: String {
            name
        }
    }

    private nonisolated static let cases = AgentEngineKind.allCases.flatMap { kind in
        AgentGlyphTests.FontChoice.allCases.flatMap { font in
            KiteSkyTheme.Variant.allCases.flatMap { variant in
                Screen.allCases.map { Case(kind: kind, font: font, variant: variant, screen: $0) }
            }
        }
    }

    static func bytes(of screen: Screen) -> String {
        switch screen {
        case .claude:
            ClaudeStyleFixture.chunks(count: claudeFrames).map { String(decoding: $0, as: UTF8.self) }.joined()
        case .text:
            AgentSequences.hideCursor + AgentTextFixture.samples.map(textLine).joined(separator: AgentSequences.newline)
        }
    }

    /// `│ <sample><padding> │`, padded by the agent's width.
    private static func textLine(_ sample: AgentTextSample) -> String {
        let padding = String(repeating: " ", count: max(0, textBoxWidth - 4 - sample.agentWidth))
        return "\u{2502} " + sample.text + padding + " \u{2502}"
    }

    /// `TerminalRenderSnapshotTests.directoryVariable`, readable outside the main actor.
    private nonisolated static let snapshotVariable = "KITE_SNAPSHOT_DIR"

    private nonisolated static var isEnabled: Bool {
        ProcessInfo.processInfo.environment[snapshotVariable].map { !$0.isEmpty } ?? false
    }

    @Test(.enabled(if: isEnabled, "set KITE_SNAPSHOT_DIR to render"), arguments: cases)
    func agentScreenRenders(_ render: Case) throws {
        let engine = try AgentEngines.make(render.kind, variant: render.variant, fontName: render.font.fontName)
        engine.output(Self.bytes(of: render.screen))
        let rep = try engine.snapshot()
        let ink = AgentInk(rep).inkCount(in: CGRect(x: 0, y: 0, width: rep.pixelsWide, height: rep.pixelsHigh))
        #expect(Double(ink) >= Self.minimumInkFraction * Double(rep.pixelsWide * rep.pixelsHigh))
        try Self.write(rep, name: render.name)
    }

    /// Writes `rep` as `<name>.png` into `KITE_SNAPSHOT_DIR` when it is set.
    static func write(_ rep: NSBitmapImageRep, name: String) throws {
        guard let directory = TerminalRenderSnapshotTests.snapshotDirectory else {
            return
        }
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let data = try #require(rep.representation(using: .png, properties: [:]))
        try data.write(to: directory.appending(path: name + ".png"))
    }
}
