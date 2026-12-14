import SwiftUI

/// The editor panel's content (SPLIT, ADR 2026-12-04 editor-split-panes): one column per editor pane, each its tab band
/// (`EditorTabBarView`), the path bar of its tab and its main area (`WorkspaceMainView`); while split, the divider
/// (`EditorPaneDivider`) between them and an accent line under the focused pane's band. The error banner sits in the
/// focused pane's column. During a tab drag the edge drop zones (`EditorEdgeDropZones`) lie over the main areas, below
/// the bands, so a drop on a band still goes to that band.
///
/// The primary column keeps its place in the view tree whether the area is split or not, so splitting never rebuilds
/// its editor or re-hosts its terminal.
struct EditorPanesView<Banner: View>: View {
    let viewModel: WorkspaceViewModel
    let bandHeight: CGFloat
    /// Window-drag space before the primary band's first tab (the traffic lights while the sidebar is hidden).
    let leadingInset: CGFloat
    let showsPathBar: Bool
    @ViewBuilder let banner: Banner

    /// The divider's place while it is dragged; `nil` otherwise (the stored place).
    @State private var liveFraction: Double?
    /// The panes files hover over (`EditorPaneFileDrop`).
    @State private var fileHover: Set<EditorPane> = []
    @Environment(\.uiScale) private var scale
    @Environment(\.palette) private var palette

    /// The coordinate space of the panes' row (the divider's drag reads its location in it).
    private var space: String {
        "EditorPanesView.row"
    }

    var body: some View {
        let tabs = viewModel.editorTabs
        GeometryReader { proxy in
            let isSplit = tabs.isSplit
            let divider = isSplit ? Layout.hairlineWidth : 0
            let primary = isSplit ? primaryWidth(in: proxy.size.width - divider) : proxy.size.width
            HStack(spacing: 0) {
                column(.primary, isSplit: isSplit)
                    .frame(width: primary)
                if isSplit {
                    EditorPaneDivider(
                        tabs: tabs, areaWidth: proxy.size.width - divider, bandHeight: bandHeight,
                        space: space, liveFraction: $liveFraction
                    )
                    column(.secondary, isSplit: true)
                        .frame(maxWidth: .infinity)
                }
            }
            .coordinateSpace(.named(space))
            .overlay {
                if viewModel.tabDrag.isDragging || viewModel.tabDrag.edgeTarget != nil {
                    EditorEdgeDropZones(
                        handler: TabStripDragHandler(workspace: viewModel), isSplit: isSplit, primaryWidth: primary
                    )
                    .padding(.top, bandHeight)
                }
            }
        }
    }

    private func primaryWidth(in width: CGFloat) -> CGFloat {
        var layout = viewModel.editorTabs.panes
        if let liveFraction {
            layout.fraction = liveFraction
        }
        return layout.primaryWidth(in: width, minimumPaneWidth: scale.length(Layout.editorPaneMinWidth))
    }

    private func column(_ pane: EditorPane, isSplit: Bool) -> some View {
        let isFocused = viewModel.editorTabs.panes.focusedPane == pane
        return VStack(spacing: 0) {
            EditorTabBarView(
                viewModel: viewModel, height: bandHeight, leadingInset: pane == .primary ? leadingInset : 0,
                pane: pane, showsWindowButtons: !isSplit || pane == .secondary
            )
            .overlay(alignment: .bottom) {
                if isSplit, isFocused {
                    palette.accent
                        .frame(height: Layout.editorPaneFocusMarkHeight)
                        .allowsHitTesting(false)
                        .accessibilityHidden(true)
                }
            }
            .zIndex(1) // Above the content backgrounds that extend into the row (see `WorkspaceView`).
            pathBar(pane)
            if isFocused, ContainerReveal.messageHost(in: viewModel.containerLayout) == .editorArea {
                banner // Under Maximize Terminal it is the panel's (`WorkspaceView`, CROSSMODE F9).
            }
            if isFocused, ContainerReveal.terminalNoticesHost(in: viewModel.containerLayout) == .editorArea {
                TerminalNoticesView(viewModel: viewModel.terminal) // Tabs layout: the panel is hidden (F7).
            }
            mainArea(pane)
        }
        .accessibilityElement(children: .contain)
        .modifier(EditorPaneFileDrop(
            project: viewModel.project.url, pane: pane, bandHeight: bandHeight, showsTerminal: showsTerminal(in: pane),
            takesFiles: !viewModel.tabDrag.isDragging, isHovered: hoverBinding(pane)
        ))
    }

    private func mainArea(_ pane: EditorPane) -> some View {
        WorkspaceMainView(viewModel: viewModel, pane: pane)
            // [layout] step 24: the main area takes only the height left under the top row and the banner, even
            // when its content (Get Info, the project summary) is taller: that content is cut off at the bottom.
            // The mask ignores the safe area, so only the bottom overflow is cut: the content's background still
            // reaches up under the top row (as `.clipped()` would not allow).
            .frame(minHeight: 0, maxHeight: .infinity, alignment: .top)
            .mask { Rectangle().ignoresSafeArea() }
            .overlay {
                // Under the path bar, so its border crosses no text (FR-PRJ-15).
                if fileHover.contains(pane), !showsTerminal(in: pane) {
                    EditorDropHighlight()
                }
            }
    }

    private func showsTerminal(in pane: EditorPane) -> Bool {
        viewModel.editorTabs.activeTab(in: pane)?.terminal != nil
    }

    private func hoverBinding(_ pane: EditorPane) -> Binding<Bool> {
        Binding(
            get: { fileHover.contains(pane) },
            set: { isHovered in
                if isHovered {
                    fileHover.insert(pane)
                } else {
                    fileHover.remove(pane)
                }
            }
        )
    }

    /// The pane's tab's breadcrumb under its band, unless Settings > Appearance > Show path bar is off; a diff tab's
    /// header always (it holds the diff's controls).
    @ViewBuilder private func pathBar(_ pane: EditorPane) -> some View {
        if let tab = viewModel.editorTabs.activeTab(in: pane), let diff = tab.diff {
            DiffHeaderView(viewModel: viewModel, tab: tab, diff: diff)
        } else if showsPathBar, let tab = viewModel.editorTabs.activeTab(in: pane), tab.isFile {
            EditorBreadcrumbView(segments: Breadcrumb.segments(
                for: tab.url, projectRoot: viewModel.project.url, projectName: viewModel.projectName
            ))
        }
    }
}
