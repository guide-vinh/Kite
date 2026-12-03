import AppKit
import CoreKit
@testable import Kite
import SwiftUI
import Testing

/// POL2 evidence (`KITE_SNAPSHOT_DIR`, `pol2-rail-marks-<light|dark>.png`): the project rail's agent mark per agent.
/// Columns: Claude Code only, Codex only, both (Claude Code wins, as the rail's detection decides). Rows: the
/// collapsed tile (at rest and current), the expanded row (at rest and current), the hover hint. Fakes only.
@MainActor
@Suite(.tags(.rendering), .runsRendering)
struct ProjectRailAgentMarkSnapshotTests {
    private static let gap: CGFloat = 12
    private static let columnWidth: CGFloat = 230
    private static let size = NSSize(width: 3 * columnWidth + 4 * gap, height: 420)

    private static func item(_ name: String, _ activities: [TerminalForegroundActivity]) -> ProjectRailItem {
        ProjectRailItem(
            url: URL(filePath: "/Developer/\(name)", directoryHint: .isDirectory),
            snapshot: ProjectRailSnapshot(branch: "main", changedFileCount: 3),
            terminal: ProjectTerminalStatus(activities: activities)
        )
    }

    private static var items: [ProjectRailItem] {
        let claude = TerminalForegroundActivity.running(processNames: ["claude"])
        let codex = TerminalForegroundActivity.running(processNames: ["codex"])
        return [item("harbor", [claude]), item("lighthouse", [codex]), item("orchard", [codex, claude])]
    }

    private func column(_ item: ProjectRailItem) -> some View {
        VStack(alignment: .leading, spacing: Self.gap) {
            HStack(spacing: Self.gap) {
                ProjectRailTileContent(
                    item: item,
                    isCurrent: false,
                    isHovered: false,
                    isPressed: false,
                    isFocused: false
                )
                ProjectRailTileContent(
                    item: item,
                    isCurrent: true,
                    isHovered: false,
                    isPressed: false,
                    isFocused: false
                )
            }
            ProjectRailRowContent(item: item, isCurrent: false, isHovered: false, isPressed: false, isFocused: false)
            ProjectRailRowContent(item: item, isCurrent: true, isHovered: false, isPressed: false, isFocused: false)
            ProjectRailPopoverView(item: item, isCurrent: false, shortcutSlot: nil)
        }
        .frame(width: Self.columnWidth, alignment: .topLeading)
    }

    @Test(.enabled(if: SnapshotRenderer.isEnabled))
    func eachAgentsMarkOnTheRail() async throws {
        let directory = try #require(try SnapshotRenderer.outputDirectory())
        let palette = Palette(theme: .kiteSky)
        for (appearanceName, appearance) in RenderMatrix(suite: Self.self).appearances() {
            let content = HStack(alignment: .top, spacing: Self.gap) {
                ForEach(Array(Self.items.enumerated()), id: \.offset) { _, item in
                    column(item)
                }
            }
            .padding(Self.gap)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .background(palette.shellBackground)
            .environment(\.palette, palette)
            let window = SnapshotRenderer.window(with: content, appearance: appearance, size: Self.size)
            try await Task.sleep(for: SnapshotRenderer.settleTime)
            try await SnapshotRenderer.render(
                window,
                name: "pol2-rail-marks",
                appearance: appearanceName,
                in: directory
            )
            window.close()
        }
    }
}
