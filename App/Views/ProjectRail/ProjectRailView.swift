import SwiftUI

/// The project rail (project rail spec §1): one tile per open project in rail order, with the footer pinned at the
/// bottom. Collapsed: 52 pt avatar tiles. Expanded (`viewModel.isExpanded`, unless
/// `\.projectRailForcesCollapsed`): the
/// "Projects · N open" header, then 212 pt rows with names and status. `current` is this window's project (the active
/// tile). Starts the app-wide terminal poll when it appears (so never before the first project window).
///
/// The tiles sit in a plain stack while they fit (`ViewThatFits`). When they do not, the rail shows the first tiles in
/// rail order that fit whole, and a "+N" control under them counts the rest and opens the project switcher (UX2-16,
/// `ProjectRailOverflow`, `ProjectRailMoreButton`); it never shows a tile cut by the edge. The current project's tile
/// always shows (in the last place when it is not among the first), and nothing shows until the rail's height is
/// known, so no first frame has "+N" alone (review A m4). Dragging a tile shows the insertion line at the drop slot
/// (`ProjectRailDropDelegate`); the shown tiles are in rail order, and their slots map to the rail's
/// (`ProjectRailOverflow.railSlot`).
struct ProjectRailView: View {
    let viewModel: ProjectRailViewModel
    let current: URL
    /// Where Open Folder / recent errors go: this window's banner.
    let errors: WorkspaceErrorReporter?
    /// The "+N" control's action: opens the project switcher (`nil` in tests that only draw the rail).
    let showAllProjects: (() -> Void)?
    /// The slot a dragged tile would drop into (the insertion line), `nil` when no rail tile hovers the rail.
    @State private var dropSlot: Int?
    /// The height the overflowing rail has for its tiles (above "+N"); `nil` until it was measured.
    @State private var overflowHeight: CGFloat?
    @Environment(\.uiScale) private var scale
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.projectRailForcesCollapsed) private var forcesCollapsed
    @Environment(\.worktreeActions) private var worktreeActions

    /// `dropSlot` starts set only in snapshot tests, to draw the insertion line without a live drag.
    init(
        viewModel: ProjectRailViewModel,
        current: URL,
        errors: WorkspaceErrorReporter?,
        dropSlot: Int? = nil,
        showAllProjects: (() -> Void)? = nil
    ) {
        self.viewModel = viewModel
        self.current = current
        self.errors = errors
        self.showAllProjects = showAllProjects
        _dropSlot = State(initialValue: dropSlot)
    }

    var body: some View {
        VStack(spacing: 0) {
            // Step 52, above the projects.
            ProjectRailCoordinatorTile(isExpanded: isExpanded, project: current, errors: errors)
            if isExpanded {
                ProjectRailHeaderView(openCount: viewModel.items.count)
            }
            let entries = arrangedEntries
            ViewThatFits(in: .vertical) {
                VStack(spacing: 0) {
                    tiles(entries, groups: ProjectRailGroupMove.groups(of: entries)) {
                        ProjectRailArrangement.railSlot(forEntrySlot: $0, entries: entries, count: entries.count)
                    }
                    Spacer(minLength: 0)
                }
                overflowingTiles(entries)
            }
            ProjectRailFooterView(viewModel: viewModel, errors: errors)
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Text("projectRail.label", tableName: "ProjectRail"))
        .task {
            viewModel.startPolling()
        }
    }

    /// The tiles as drawn: rail order, each main repository's linked worktrees right under it (G5-C).
    private var arrangedEntries: [ProjectRailEntry] {
        let facts = worktreeActions?.facts
        return ProjectRailArrangement.entries(viewModel.items, facts: { facts?.fact(for: $0) })
    }

    /// Only whole tiles, then "+N" for the rest.
    private func overflowingTiles(_ entries: [ProjectRailEntry]) -> some View {
        let split = overflow(total: entries.count)
        let shown = split.shownIndices(currentIndex: entries.firstIndex { $0.item.url == current })
        return VStack(spacing: 0) {
            Color.clear
                .frame(maxHeight: .infinity)
                .overlay(alignment: .top) {
                    tiles(shown.map { entries[$0] }, groups: ProjectRailGroupMove.groups(of: entries)) {
                        ProjectRailArrangement.railSlot(
                            forEntrySlot: ProjectRailOverflow.railSlot(forShownSlot: $0, shownIndices: shown),
                            entries: entries, count: entries.count
                        )
                    }
                }
                .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { overflowHeight = $0 }
            ProjectRailMoreButton(hiddenCount: split.hiddenCount, isExpanded: isExpanded) {
                showAllProjects?()
            }
        }
        .opacity(overflowHeight == nil ? Layout.hiddenOpacity : Layout.fullOpacity)
    }

    private func overflow(total: Int) -> ProjectRailOverflow {
        ProjectRailOverflow(
            total: total, available: overflowHeight ?? 0, top: topPadding,
            rowHeight: rowHeight, gap: rowGap,
            bottom: scale.length(Layout.projectRailBottomPadding)
        )
    }

    /// `railSlot`: the rail's drop slot for a slot between these tiles (the same slot when they are the whole rail).
    /// `groups`: the whole rail as drawn, for the tiles' Move Up / Move Down (a hidden group still counts).
    private func tiles(
        _ entries: [ProjectRailEntry], groups: [[URL]], railSlot: @escaping (Int) -> Int
    ) -> some View {
        let frames = rowFrames(count: entries.count)
        let joins = Dictionary(
            zip(entries.map(\.id), ProjectRailEntry.joins(of: entries)), uniquingKeysWith: { first, _ in first }
        )
        return VStack(spacing: rowGap) {
            ForEach(entries) { entry in
                ProjectRailTileView(
                    viewModel: viewModel, item: entry.item, current: current, role: entry.role,
                    isDraggable: entry.isDraggable, join: joins[entry.id] ?? .none, groups: groups
                )
            }
        }
        .padding(.top, topPadding)
        .padding(.bottom, scale.length(Layout.projectRailBottomPadding))
        .overlay(alignment: .top) {
            insertionLine(frames: frames)
        }
        .onDrop(
            of: [ProjectRailDragItem.type],
            delegate: ProjectRailDropDelegate(
                viewModel: viewModel, rowFrames: frames, slot: $dropSlot, reduceMotion: reduceMotion,
                railSlot: railSlot
            )
        )
    }

    @ViewBuilder private func insertionLine(frames: [CGRect]) -> some View {
        if let dropSlot, let centre = ProjectRailDropTarget.lineY(forSlot: dropSlot, rowFrames: frames, gap: rowGap) {
            ProjectRailInsertionLine(isExpanded: isExpanded)
                .offset(y: centre - Layout.projectRailInsertionLineSize.height / 2)
                .allowsHitTesting(false)
        }
    }

    /// The rows' frames in the stack (from the same constants the stack is laid out with).
    private func rowFrames(count: Int) -> [CGRect] {
        ProjectRailDropTarget.rowFrames(
            count: count, top: topPadding, rowHeight: rowHeight, gap: rowGap
        )
    }

    /// Whether this window draws the rail expanded (a maximized terminal keeps it collapsed).
    private var isExpanded: Bool {
        viewModel.showsExpanded(forcedCollapsed: forcesCollapsed)
    }

    /// Expanded, the header already spaces the first row from the title row.
    private var topPadding: CGFloat {
        isExpanded ? 0 : scale.length(Layout.projectRailTopPadding)
    }

    /// Collapsed, the tiles' height and gap grow with the tile (`ProjectRailViewModel.tileScale`), so the column keeps
    /// its proportions.
    private var tileScale: UIScale {
        viewModel.tileScale(at: scale, forcedCollapsed: forcesCollapsed)
    }

    private var rowHeight: CGFloat {
        tileScale.length(Layout.projectRailTileHeight)
    }

    private var rowGap: CGFloat {
        isExpanded ? scale.length(Layout.projectRailRowGap) : tileScale.length(Layout.projectRailTileGap)
    }
}
