import SwiftUI

/// The editor tab strip above the main area, styled like the terminal strip (`TabStripBackground`, the bottom
/// hairline, separators between tabs, the active tab's accent line) but without a New Tab button. Tabs are
/// natural-width up to a maximum and shrink equally when space runs out; at their minimum width the strip scrolls
/// (`TerminalTabStripLayout` with no "+" width), and the active tab is scrolled into view when it changes.
struct EditorTabBarView: View {
    let viewModel: WorkspaceViewModel

    @Namespace private var indicatorNamespace
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.palette) private var palette

    private var tabs: EditorTabsViewModel {
        viewModel.editorTabs
    }

    var body: some View {
        GeometryReader { proxy in
            let layout = TerminalTabStripLayout(
                available: proxy.size.width,
                count: tabs.tabs.count,
                minimumTabWidth: Layout.editorTabMinWidth,
                maximumTabWidth: Layout.editorTabMaxWidth,
                newTabWidth: Layout.editorTabStripNewTabWidth
            )
            ScrollViewReader { scroller in
                ScrollView(.horizontal, showsIndicators: false) {
                    tabRow(maxWidth: layout.tabMaximumWidth)
                }
                .scrollDisabled(!layout.tabsOverflow)
                .onChange(of: tabs.activeTabID, initial: true) { _, id in
                    if let id {
                        scroller.scrollTo(id)
                    }
                }
            }
            .frame(width: proxy.size.width, height: proxy.size.height, alignment: .leading)
        }
        .frame(height: Layout.editorTabBarHeight)
        .background(alignment: .bottom) {
            // The strip's bottom hairline; the active tab's accent line covers it.
            palette.separator.frame(height: Layout.hairlineWidth)
        }
        .background(palette.tabStripBackground)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Text("editor.tabs.label", tableName: "Editor"))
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
        .frame(height: Layout.editorTabBarHeight)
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
