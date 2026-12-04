import AppKit
import SwiftUI

/// The editor area's terminals (TERMTAB, ADR 2026-12-03): each editor-area tab's content as the panel draws it
/// (`TerminalTabContentView` on the terminal theme's surface, with its Chat, `ChatTabHost`), stacked, only the active
/// one visible and hit-testable. A tab keeps its place here while it is in the editor area, so switching editor tabs
/// never re-hosts its view; moving it to the panel takes the session's view into the panel's container (the session
/// and its process stay).
///
/// `focusRequest` (`EditorTabsViewModel.terminalFocusRequest`) gives the active terminal the keyboard: a click on its
/// chip, Show Next / Previous Tab, or the focus coming back to the editor.
struct EditorAreaTerminalsView: View {
    let terminal: TerminalTabsViewModel
    let chat: TerminalChatViewModel?
    /// The active editor tab's terminal; `nil` while a file or diff tab (or none) is active.
    let activeTerminalID: UUID?
    let focusRequest: Int

    var body: some View {
        VStack(spacing: 0) {
            // The panel is hidden (ADR 2026-12-04 terminal-layout-mode): its notices over the shown terminal (never
            // over
            // a file tab, which this view lies over).
            if terminal.showsTerminalsAsTabs, activeTerminalID != nil {
                TerminalNoticesView(viewModel: terminal)
            }
            tabsContent
        }
        .task(id: focusRequest) {
            focusActiveTerminal()
        }
    }

    private var tabsContent: some View {
        ZStack {
            ForEach(terminal.editorAreaTabs) { tab in
                let isActive = tab.id == activeTerminalID
                withChat(tab: tab, isActive: isActive) {
                    content(tab, isActive: isActive)
                }
                .background(Palette(theme: terminal.terminalThemeID).terminalBackground)
                .opacity(isActive ? Layout.fullOpacity : Layout.hiddenOpacity)
                .allowsHitTesting(isActive)
                .accessibilityHidden(!isActive)
            }
        }
    }

    @ViewBuilder private func withChat(
        tab: TerminalTab, isActive: Bool, @ViewBuilder terminal content: () -> some View
    ) -> some View {
        if let chat {
            ChatTabHost(chat: chat, tab: tab, isSelected: isActive, terminal: content)
        } else {
            content()
        }
    }

    private func content(_ tab: TerminalTab, isActive: Bool) -> some View {
        TerminalTabContentView(
            tab: tab, isSelected: isActive, mayTakeFocus: { terminal.mayTakeFocus(tabID: tab.id) },
            isPlacedHere: { tab.isInEditorArea },
            onRestart: { terminal.restart(id: tab.id) },
            onFocusChange: { isFocused in terminal.updateFocus(tabID: tab.id, isFocused: isFocused) },
            resumeOffer: terminal.resumeOffer(ofTab: tab.id),
            onResume: { Task { await terminal.resume(tabID: tab.id) } },
            onDismissResume: { terminal.dismissResumeOffer(tabID: tab.id) }
        )
    }

    /// Makes the active terminal's view the window's first responder (nothing without one, a window, or while hidden).
    private func focusActiveTerminal() {
        guard focusRequest > 0, let id = activeTerminalID,
              let view = terminal.tabs.first(where: { $0.id == id })?.hostedView, let window = view.window,
              !view.isHiddenOrHasHiddenAncestor
        else {
            return
        }
        window.makeFirstResponder(view)
    }
}
