import SwiftUI

/// The editor tab strip: the main column's top row, level with the traffic lights and the sidebar's title row (its
/// `height` is the window's `titlebarGeometry.rowHeight`). Styled like the terminal strip (`TabStripBackground`, the
/// bottom hairline inside the row, separators between tabs, the active tab's accent line) but without a New Tab
/// button. Tabs are natural-width up to a maximum and shrink equally when space runs out; at their minimum width the
/// strip scrolls (`TerminalTabStripLayout` with no "+" width), and the active tab is scrolled into view when it
/// changes. The Info button (Get Info popover) sits at the trailing end while the active tab shows a text file.
///
/// Empty strip space acts as the title bar: while the tabs do not overflow, the scroll view is only as wide as its
/// tabs and a `WindowDragStrip` fills the rest of the row up to the Info button; dragging it moves the window and a
/// double-click runs the system's title-bar double-click action (zoom by default). Tabs keep their own clicks.
struct EditorTabBarView: View {
    let viewModel: WorkspaceViewModel
    /// The strip's height: the window's traffic-light row.
    let height: CGFloat
    /// Window-drag space before the first tab: the traffic lights' width while the sidebar column is hidden (the
    /// strip then starts at the window's leading edge), otherwise 0.
    var leadingInset: CGFloat = 0

    @Namespace private var indicatorNamespace
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.palette) private var palette

    private var tabs: EditorTabsViewModel {
        viewModel.editorTabs
    }

    var body: some View {
        HStack(spacing: 0) {
            if leadingInset > 0 {
                WindowDragStrip() // Under the traffic lights while the sidebar is hidden.
                    .frame(width: leadingInset)
            }
            GeometryReader { proxy in
                HStack(spacing: 0) {
                    scroller(available: proxy.size.width)
                        .layoutPriority(1) // Overflowing tabs take the whole width.
                    WindowDragStrip() // The empty space right of the tabs (none while they overflow).
                }
                .frame(width: proxy.size.width, height: proxy.size.height)
            }
            if tabs.activeTab?.editor.document != nil {
                EditorInfoButton(detail: viewModel.detail.content, icons: viewModel.icons)
                    .padding(.horizontal, Layout.spacingLarge)
            }
        }
        .frame(height: height)
        .background(alignment: .bottom) {
            // The strip's bottom hairline, inside the row; the active tab's accent line covers it.
            palette.separator.frame(height: Layout.hairlineWidth)
        }
        .background(palette.tabStripBackground)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Text("editor.tabs.label", tableName: "Editor"))
    }

    private func scroller(available: CGFloat) -> some View {
        let layout = TerminalTabStripLayout(
            available: available,
            count: tabs.tabs.count,
            minimumTabWidth: Layout.editorTabMinWidth,
            maximumTabWidth: Layout.editorTabMaxWidth,
            newTabWidth: Layout.editorTabStripNewTabWidth
        )
        return ScrollViewReader { scroller in
            ScrollView(.horizontal, showsIndicators: false) {
                tabRow(maxWidth: layout.tabMaximumWidth)
            }
            .scrollDisabled(!layout.tabsOverflow)
            // Without overflow the scroll view hugs its tabs, leaving the rest of the row to the drag strip.
            .fixedSize(horizontal: !layout.tabsOverflow, vertical: false)
            .onChange(of: tabs.activeTabID, initial: true) { _, id in
                if let id {
                    scroller.scrollTo(id)
                }
            }
        }
    }

    private func tabRow(maxWidth: CGFloat) -> some View {
        HStack(spacing: 0) {
            ForEach(Array(tabs.tabs.enumerated()), id: \.element.id) { index, tab in
                button(for: tab, showsLeadingSeparator: index > 0)
                    .frame(minWidth: Layout.editorTabMinWidth, maxWidth: maxWidth)
                    .fixedSize(horizontal: true, vertical: false)
                    .id(tab.id)
            }
        }
        .frame(height: height)
        .animation(Motion.tabIndicator(reduceMotion: reduceMotion), value: tabs.activeTabID)
    }

    private func button(for tab: EditorTab, showsLeadingSeparator: Bool) -> some View {
        let id = tab.id
        return EditorTabButton(
            tab: tab,
            isActive: id == tabs.activeTabID,
            showsLeadingSeparator: showsLeadingSeparator,
            help: EditorTabLabel.help(for: tab.url, projectRoot: viewModel.project.url),
            indicatorNamespace: indicatorNamespace,
            menu: viewModel.editorTabMenu(for: tab)
        ) {
            Task { await tabs.selectFromStrip(id) }
        } onKeepOpen: {
            tabs.keepOpen(id)
        } onClose: {
            Task { await tabs.close(id) }
        } perform: { action in
            viewModel.perform(action, from: viewModel.editorTabMenu(for: tab))
        }
    }
}
