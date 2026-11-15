import SwiftUI

/// The project rail (project rail spec §1): one tile per open project in rail order, scrolling when they do not fit,
/// with the footer pinned at the bottom. Collapsed: 52 pt avatar tiles. Expanded (`viewModel.isExpanded`): the
/// "Projects · N open" header, then 212 pt rows with names and status. `current` is this window's project (the active
/// tile). Starts the app-wide terminal poll when it appears (so never before the first project window).
///
/// The tiles sit in a plain stack while they fit and in a scroll view only when they overflow (`ViewThatFits`): a
/// scroll view in the split view's sidebar column rendered blank in the hosted window captures (brief 28 report). The
/// scroll view's top and bottom 8 pt fade out (spec §2, overflow), and a "+N" control under it counts the tiles not
/// shown in full and opens the project switcher (UX2-16, `ProjectRailMoreButton`). Dragging a tile shows the insertion
/// line at the drop slot (`ProjectRailDropDelegate`).
struct ProjectRailView: View {
    let viewModel: ProjectRailViewModel
    let current: URL
    /// Where Open Folder / recent errors go: this window's banner.
    let errors: WorkspaceErrorReporter?
    /// The "+N" control's action: opens the project switcher (`nil` in tests that only draw the rail).
    let showAllProjects: (() -> Void)?
    /// The slot a dragged tile would drop into (the insertion line), `nil` when no rail tile hovers the rail.
    @State private var dropSlot: Int?
    /// The overflowing scroll view's visible band, in the tiles' coordinates (for the "+N" count).
    @State private var scrollTop: CGFloat = 0
    @State private var viewportHeight: CGFloat = 0
    @Environment(\.uiScale) private var scale
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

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
            if viewModel.isExpanded {
                ProjectRailHeaderView(openCount: viewModel.items.count)
            }
            ViewThatFits(in: .vertical) {
                VStack(spacing: 0) {
                    tiles
                    Spacer(minLength: 0)
                }
                VStack(spacing: 0) {
                    scrollingTiles
                    ProjectRailMoreButton(hiddenCount: hiddenCount, isExpanded: viewModel.isExpanded) {
                        showAllProjects?()
                    }
                }
            }
            ProjectRailFooterView(viewModel: viewModel, errors: errors)
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Text("projectRail.label", tableName: "ProjectRail"))
        .task {
            viewModel.startPolling()
        }
    }

    private var scrollingTiles: some View {
        ScrollView(.vertical) {
            tiles
                .onGeometryChange(for: CGFloat.self) { proxy in
                    proxy.frame(in: .named(Self.scrollSpace)).minY
                } action: { minY in
                    scrollTop = -minY
                }
        }
        .coordinateSpace(.named(Self.scrollSpace))
        .scrollIndicators(.never)
        .mask { ProjectRailScrollFade() }
        .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { viewportHeight = $0 }
    }

    private nonisolated static let scrollSpace = "projectRail.scroll"

    /// The tiles the scroll view does not show in full.
    private var hiddenCount: Int {
        ProjectRailOverflow.hiddenCount(
            rowFrames: rowFrames(count: viewModel.items.count), visibleTop: scrollTop, visibleHeight: viewportHeight
        )
    }

    private var tiles: some View {
        let items = viewModel.items
        let frames = rowFrames(count: items.count)
        return VStack(spacing: rowGap) {
            ForEach(items) { item in
                ProjectRailTileView(viewModel: viewModel, item: item, current: current)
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
                viewModel: viewModel, rowFrames: frames, slot: $dropSlot, reduceMotion: reduceMotion
            )
        )
    }

    @ViewBuilder private func insertionLine(frames: [CGRect]) -> some View {
        if let dropSlot, let centre = ProjectRailDropTarget.lineY(forSlot: dropSlot, rowFrames: frames, gap: rowGap) {
            ProjectRailInsertionLine(isExpanded: viewModel.isExpanded)
                .offset(y: centre - Layout.projectRailInsertionLineSize.height / 2)
                .allowsHitTesting(false)
        }
    }

    /// The rows' frames in the stack (from the same constants the stack is laid out with).
    private func rowFrames(count: Int) -> [CGRect] {
        ProjectRailDropTarget.rowFrames(
            count: count, top: topPadding, rowHeight: scale.length(Layout.projectRailTileHeight), gap: rowGap
        )
    }

    /// Expanded, the header already spaces the first row from the title row.
    private var topPadding: CGFloat {
        viewModel.isExpanded ? 0 : scale.length(Layout.projectRailTopPadding)
    }

    private var rowGap: CGFloat {
        viewModel.isExpanded ? scale.length(Layout.projectRailRowGap) : scale.length(Layout.projectRailTileGap)
    }
}
