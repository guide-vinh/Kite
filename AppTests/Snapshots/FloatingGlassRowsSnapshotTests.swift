import AppKit
import CoreKit
@testable import Kite
import SwiftUI
import Testing

/// Opt-in evidence (`KITE_SNAPSHOT_DIR`), Floating Glass piece C, on the flat shell (Transparency off, so the sheets
/// show the colours without a desktop): `fgC-rows-<theme>-<appearance>` (tree and Changes rows at rest, hovered,
/// focused and unfocused-selected, with every status letter), `fgC-rail-…` (tiles and expanded rows in every plate,
/// footer buttons) and `fgC-chips-…` (`ChipPlate` in every `ChipState` on the tab band, the terminal panel and the
/// glass). Kite Sky and High Contrast, light and dark. No pixel assertions (renders only).
@MainActor
@Suite(.tags(.rendering), .runsRendering)
struct FloatingGlassRowsSnapshotTests {
    private static let themes: [ThemeID] = [.kiteSky, .highContrast]
    private static let root = URL(filePath: "/Developer/Kite", directoryHint: .isDirectory)

    private func render(_ name: String, size: NSSize, @ViewBuilder _ content: () -> some View) async throws {
        let directory = try #require(try SnapshotRenderer.outputDirectory())
        let matrix = RenderMatrix(suite: Self.self)
        for theme in matrix.themes(Self.themes) {
            let palette = Palette(theme: theme)
            for (appearanceName, appearance) in matrix.appearances() {
                let view = content()
                    .padding(Layout.spacingLarge.base)
                    .frame(width: size.width, height: size.height, alignment: .topLeading)
                    .background(ShellGlassBackground().environment(\.usesTransparency, false))
                    .environment(\.palette, palette)
                    .tint(palette.accent)
                let window = SnapshotRenderer.window(with: view, appearance: appearance, size: size)
                try await Task.sleep(for: SnapshotRenderer.settleTime)
                try await SnapshotRenderer.render(
                    window, name: "\(name)-\(theme.rawValue)", appearance: appearanceName, in: directory
                )
                window.close()
            }
        }
    }

    // MARK: Rows

    private static var treeRows: [FileTreeRow] {
        let packages = root.appending(path: "Packages", directoryHint: .isDirectory)
        let nodes: [(FileNode, Int, Bool)] = [
            (FileNodeFactory.folder("Packages", in: root), 0, true),
            (FileNodeFactory.folder("CoreKit", in: packages), 1, false),
            (FileNodeFactory.file("WordCounter.swift", in: packages), 1, false),
            (FileNodeFactory.file("README.md", in: root), 0, false),
            (FileNodeFactory.file("package.json", in: root), 0, false),
            (FileNodeFactory.file("Makefile", in: root), 0, false),
        ]
        return nodes.map { FileTreeRow(node: $0.0, depth: $0.1, isExpanded: $0.2) }
    }

    private static var changeRows: [GitChangeRow] {
        let kinds: [(String, GitFileStatus)] = [
            ("App/WordCounter.swift", .modified), ("App/New.swift", .added), ("docs/Old.md", .deleted),
            ("Packages/Renamed.swift", .renamed), ("project.yml", .typeChanged),
        ]
        let staged = kinds.map { GitChangeRow(change: GitStatusFactory.change($0.0, index: $0.1), section: .staged) }
        let untracked = GitChangeRow(
            change: GitStatusFactory.change("notes.txt", kind: .untracked),
            section: .untracked
        )
        let conflict = GitChangeRow(
            change: GitStatusFactory.change("Package.resolved", kind: .unmerged), section: .conflicted
        )
        return staged + [untracked, conflict]
    }

    /// Rest, hover, focused, unfocused for each row in turn.
    private static let styles: [(RowSelectionStyle, Bool)] = [
        (.none, false), (.none, true), (.focused, false), (.unfocused, false),
    ]

    private func row(_ style: RowSelectionStyle, hovered: Bool, @ViewBuilder _ content: () -> some View) -> some View {
        content()
            .padding(.horizontal, Layout.selectionHorizontalInset * 2)
            .frame(width: 260, alignment: .leading)
            .fixedSize(horizontal: false, vertical: true)
            .environment(\.backgroundProminence, style.prominence)
            .background(SelectionBackgroundView(style: style, isHovered: hovered))
    }

    @Test(.enabled(if: SnapshotRenderer.isEnabled)) func rows() async throws {
        try await render("fgC-rows", size: NSSize(width: 580, height: 330)) {
            HStack(alignment: .top, spacing: Layout.spacingXXLarge.base) {
                VStack(alignment: .leading, spacing: Layout.spacingXXSmall.base) {
                    ForEach(Array(Self.treeRows.enumerated()), id: \.offset) { index, entry in
                        let style = Self.styles[index % Self.styles.count]
                        row(style.0, hovered: style.1) { FileTreeRowView(row: entry) {} }
                    }
                }
                VStack(alignment: .leading, spacing: Layout.spacingXXSmall.base) {
                    ForEach(Array(Self.changeRows.enumerated()), id: \.offset) { index, entry in
                        let style = Self.styles[index % Self.styles.count]
                        row(style.0, hovered: style.1) { GitChangeRowView(row: entry) }
                    }
                }
            }
        }
    }

    // MARK: Rail

    @Test(.enabled(if: SnapshotRenderer.isEnabled)) func rail() async throws {
        let item = ProjectRailItem(
            url: Self.root,
            snapshot: ProjectRailSnapshot(branch: "feature/project-rail", changedFileCount: 3),
            terminal: ProjectTerminalStatus(isTerminalRunning: true, claude: .running)
        )
        let states: [(Bool, Bool, Bool)] = [
            (false, false, false), (false, true, false), (false, false, true), (true, false, false),
        ]
        try await render("fgC-rail", size: NSSize(width: 560, height: 300)) {
            HStack(alignment: .top, spacing: Layout.spacingXXLarge.base) {
                VStack(spacing: Layout.projectRailTileGap.base) {
                    ForEach(Array(states.enumerated()), id: \.offset) { _, state in
                        ProjectRailTileContent(
                            item: item, isCurrent: state.0, isHovered: state.1, isPressed: state.2, isFocused: false
                        )
                    }
                    ProjectRailFooterButtonContent(isHovered: true, isPressed: false) {
                        Image(systemName: SymbolName.railOpenFolder)
                    }
                    ProjectRailFooterButtonContent(isHovered: false, isPressed: false) {
                        Image(systemName: SymbolName.railToggle)
                    }
                }
                VStack(spacing: Layout.projectRailRowGap.base) {
                    ForEach(Array(states.enumerated()), id: \.offset) { _, state in
                        ProjectRailRowContent(
                            item: item, isCurrent: state.0, isHovered: state.1, isPressed: state.2, isFocused: false
                        )
                    }
                }
            }
        }
    }

    // MARK: Chips (Lead nice-to-have 5)

    @Test(.enabled(if: SnapshotRenderer.isEnabled)) func chipStates() async throws {
        let states: [ChipState] = [.rest, .hover, .selected, .pressed]
        let surfaces: [(ChipSurface, ColorAssetName?)] = [
            (.band, .tabStripBackground), (.terminalPanel, .terminalBackground), (.glass, nil),
        ]
        try await render("fgC-chips", size: NSSize(width: 520, height: 200)) {
            VStack(alignment: .leading, spacing: Layout.spacingMedium.base) {
                ForEach(Array(surfaces.enumerated()), id: \.offset) { _, surface in
                    ChipStatesRow(states: states, surface: surface.0, background: surface.1)
                }
            }
        }
    }
}

/// One surface's row of chips in every state, for `FloatingGlassRowsSnapshotTests.chipStates`.
private struct ChipStatesRow: View {
    let states: [ChipState]
    let surface: ChipSurface
    let background: ColorAssetName?
    @Environment(\.palette) private var palette

    var body: some View {
        HStack(spacing: Layout.spacingMedium.base) {
            ForEach(Array(states.enumerated()), id: \.offset) { _, state in
                Text(verbatim: "\(state)")
                    .uiFont(Typography.callout)
                    .foregroundStyle(state == .rest || state == .hover ? palette.secondaryLabel : palette.label)
                    .frame(width: 100, height: Layout.editorTabChipHeight.base)
                    .background(ChipPlate(state: state, isSelected: false, surface: surface))
            }
        }
        .padding(Layout.spacingMedium.base)
        .background(background.map { palette.asset($0) } ?? palette.clear)
    }
}
