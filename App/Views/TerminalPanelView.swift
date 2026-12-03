import AppKit
import SwiftUI

/// The workspace's bottom panel: the fallback notice, New AI Session's notice and the coordinator's hint (if any) above
/// the terminal header (its pills), over the selected tab's terminal; or the loading / no-tabs state without a header.
///
/// Every tab's content stays in a `ZStack` while the tab exists; only the selected one is visible. Session views are
/// therefore never recreated when switching tabs (they are owned by the sessions anyway), nor when the theme, the
/// appearance or the font changes (the view model re-applies those to the open sessions).
///
/// The Terminal tool window's key focuses the selected tab's terminal view (`focusRequest`, `takeFocusRequest`).
struct TerminalPanelView: View {
    let viewModel: TerminalTabsViewModel
    /// Grows with each focus request of the Terminal tool window (`ToolWindowsViewModel.focusRequest(for:)`).
    var focusRequest = 0
    /// `true` once per new focus request (`ToolWindowsViewModel.takeFocusRequest(for:)`).
    var takeFocusRequest: @MainActor () -> Bool = { false }
    /// The header's Maximize Terminal button (`nil`: none, a panel shown on its own).
    var maximize: TerminalMaximizeControl?
    /// Room before the header's first pill (the traffic lights while maximized, `TerminalTabBarView.leadingInset`).
    var headerLeadingInset: CGFloat = 0
    /// The workspace's image viewer (G11), drawn over the tabs' area while open; `nil`: none (a panel shown alone).
    var imageViewer: TerminalImageViewerViewModel?
    /// Each tab's Chat (CHATVIEW): its pane or its place in the tab's area, and the tab bar's control; `nil`: none.
    var chat: TerminalChatViewModel?
    /// The header's pill drags (DRAGTABS); `nil`: none (a panel shown on its own).
    var drag: TabStripDragHandler?

    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        VStack(spacing: 0) {
            if viewModel.showsFallbackNotice {
                TerminalFallbackNoticeView {
                    viewModel.dismissFallbackNotice()
                }
                Divider()
            }
            if let notice = viewModel.aiSessionNotice {
                TerminalAISessionNoticeView(notice: notice) {
                    viewModel.dismissAISessionNotice()
                }
                Divider()
            }
            if viewModel.showsCoordinatorHint {
                TerminalCoordinatorHintView {
                    viewModel.dismissCoordinatorHint()
                }
                Divider()
            }
            content
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        // The surround is the terminal theme's surface (no seam when it differs from the app theme); the tab strip
        // and the other chrome keep the app theme.
        .background(Palette(theme: viewModel.terminalThemeID).terminalBackground)
        .onChange(of: colorScheme, initial: true) { _, scheme in
            viewModel.applyAppearance(isDark: scheme == .dark)
        }
        .task {
            await viewModel.activate()
        }
        .task(id: focusRequest) {
            if takeFocusRequest() {
                focusSelectedTab()
            }
        }
    }

    /// Makes the selected tab's terminal view the window's first responder (nothing without a tab or a window, and
    /// nothing while the view is hidden: a hidden project's terminal stays in the window, and would take the keys typed
    /// in the shown project, review A M2).
    private func focusSelectedTab() {
        guard let view = viewModel.selectedTab?.hostedView, let window = view.window,
              !view.isHiddenOrHasHiddenAncestor
        else {
            return
        }
        window.makeFirstResponder(view)
    }

    @ViewBuilder private var content: some View {
        if viewModel.isLoading {
            TerminalLoadingView()
        } else if viewModel.panelTabs.isEmpty {
            // The empty terminal keeps its header with "+" (spec §2 empty states).
            TerminalTabBarView(
                viewModel: viewModel, maximize: maximize, leadingInset: headerLeadingInset, chat: chat, drag: drag
            )
            TerminalEmptyStateView(canCreateTab: viewModel.canCreateTab) {
                viewModel.newTab()
            }
        } else {
            // No divider: the header's pills sit on the terminal surface.
            TerminalTabBarView(
                viewModel: viewModel, maximize: maximize, leadingInset: headerLeadingInset, chat: chat, drag: drag
            )
            if let imageViewer {
                TerminalImageViewerPane(viewer: imageViewer) {
                    tabsContent
                }
            } else {
                tabsContent
            }
        }
    }

    /// Every tab's content; only the selected one is visible.
    private var tabsContent: some View {
        ZStack {
            ForEach(viewModel.panelTabs) { tab in
                let isSelected = tab.id == viewModel.selectedTabID
                withChat(tab: tab, isSelected: isSelected) {
                    tabContent(tab, isSelected: isSelected)
                }
                .opacity(isSelected ? Layout.fullOpacity : Layout.hiddenOpacity)
                .allowsHitTesting(isSelected)
                .accessibilityHidden(!isSelected)
            }
        }
    }

    /// The tab's area with its Chat (`ChatTabHost`), or the terminal alone without Chat services.
    @ViewBuilder private func withChat(
        tab: TerminalTab, isSelected: Bool, @ViewBuilder terminal: () -> some View
    ) -> some View {
        if let chat {
            ChatTabHost(chat: chat, tab: tab, isSelected: isSelected, terminal: terminal)
        } else {
            terminal()
        }
    }

    private func tabContent(_ tab: TerminalTab, isSelected: Bool) -> some View {
        TerminalTabContentView(
            tab: tab, isSelected: isSelected, mayTakeFocus: { viewModel.mayTakeFocus(tabID: tab.id) },
            isPlacedHere: { !tab.isInEditorArea },
            onRestart: { viewModel.restart(id: tab.id) },
            onFocusChange: { isFocused in viewModel.updateFocus(tabID: tab.id, isFocused: isFocused) },
            resumeOffer: viewModel.resumeOffer(ofTab: tab.id),
            onResume: { Task { await viewModel.resume(tabID: tab.id) } },
            onDismissResume: { viewModel.dismissResumeOffer(tabID: tab.id) }
        )
    }
}
