import SwiftUI

/// The project rail (project rail spec §1): one tile per open project in rail order, scrolling when they do not fit,
/// with the footer pinned at the bottom. Collapsed: 52 pt avatar tiles. Expanded (`viewModel.isExpanded`): the
/// "Projects · N open" header, then 212 pt rows with names and status. `current` is this window's project (the active
/// tile). Starts the app-wide terminal poll when it appears (so never before the first project window).
///
/// The tiles sit in a plain stack while they fit and in a scroll view only when they overflow (`ViewThatFits`): a
/// scroll view in the split view's sidebar column rendered blank in the hosted window captures (brief 28 report). The
/// scroll view's top and bottom 8 pt fade out (spec §2, overflow). Dragging a tile shows the insertion line at the
/// drop slot (`ProjectRailDropDelegate`).
struct ProjectRailView: View {
    let viewModel: ProjectRailViewModel
    let current: URL
    /// Where Open Folder / recent errors go: this window's banner.
    let errors: WorkspaceErrorReporter?
    /// The slot a dragged tile would drop into (the insertion line), `nil` when no rail tile hovers the rail.
    @State private var dropSlot: Int?
    @Environment(\.uiScale) private var scale
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// `dropSlot` starts set only in snapshot tests, to draw the insertion line without a live drag.
    init(viewModel: ProjectRailViewModel, current: URL, errors: WorkspaceErrorReporter?, dropSlot: Int? = nil) {
        self.viewModel = viewModel
        self.current = current
        self.errors = errors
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
                ScrollView(.vertical) {
                    tiles
                }
                .scrollIndicators(.never)
                .mask { ProjectRailScrollFade() }
            }
            ProjectRailFooterView(viewModel: viewModel, errors: errors)
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Text("projectRail.label", tableName: "ProjectRail"))
        .task {
            viewModel.startPolling()
        }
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
