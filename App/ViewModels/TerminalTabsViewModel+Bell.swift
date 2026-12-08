import CoreKit
import Foundation
import TerminalKit

/// The terminal bell (Q10): one path (`TerminalSession.onBell` / `onUserInput`) into each tab's
/// `TerminalBellState`.
///
/// A tab is **in view** when it is selected, the Terminal tool window is shown and its project is the active project
/// of a window on screen (`occlusionState` contains `.visible`: a partly covered or merely inactive window counts, a
/// fully covered, minimised or hidden one does not). A window holds several projects (brief 42c), so a project is in
/// the background when its window is not on screen or another project of that window is shown; the window feeds
/// `onScreen && active` into `setWindowOnScreen(_:)` (`ProjectWindowHooks.applyVisibility()`) on every switch,
/// occlusion change and change of its projects.
extension TerminalTabsViewModel {
    /// Called with whether the Terminal tool window is shown (panel shown again is one way a tab comes into view).
    func setPanelShown(_ isShown: Bool) {
        isPanelShown = isShown
        updateViewedTab()
    }

    /// Called with whether the editor area is on screen (`ContainerReveal`: not while Maximize Terminal hides it), one
    /// way an editor-area terminal comes into view or goes out of it (CROSSMODE F11).
    func setEditorAreaShown(_ isShown: Bool) {
        isEditorAreaShown = isShown
        updateViewedTab()
    }

    /// Called with whether this project is shown in a window on screen: the window is on screen and the project is its
    /// active one (switching back to the project is one way a tab comes into view).
    func setWindowOnScreen(_ isOnScreen: Bool) {
        isWindowOnScreen = isOnScreen
        updateViewedTab()
    }

    /// How much of tab `id` the user can see right now. A tab in the editor area (TERMTAB) is in view while it is
    /// that area's active tab, or the tab the other pane shows (SPLIT), and the area is shown; its strip shows with the
    /// area, so otherwise its chip is. Maximize Terminal hides the area, strip and all.
    func bellVisibility(of id: UUID) -> TerminalBellVisibility {
        guard isWindowOnScreen else {
            return .hidden
        }
        if tabs.first(where: { $0.id == id })?.isInEditorArea == true {
            guard isEditorAreaShown else {
                return .hidden
            }
            return id == editorAreaActiveTabID || id == editorAreaOtherPaneTabID ? .inView : .stripVisible
        }
        guard isPanelShown else {
            return .hidden
        }
        return id == selectedTabID ? .inView : .stripVisible
    }

    /// Recomputes the tabs in view (the panel's selected one, the editor area's active terminal); a tab that comes into
    /// view loses its mark. Every way in goes through here: click and shortcut (`select`), the tab beside a closed one
    /// (`closeTab`), a move or an editor tab switch (`+Placement`), the panel shown again and the window back on
    /// screen (the setters above).
    func updateViewedTab() {
        let candidates = [selectedTabID, editorAreaActiveTabID, editorAreaOtherPaneTabID].compactMap(\.self)
        let viewed = Set(candidates.filter { bellVisibility(of: $0) == .inView })
        let newcomers = viewed.subtracting(viewedTabIDs)
        viewedTabIDs = viewed
        guard !newcomers.isEmpty else {
            return
        }
        for id in newcomers {
            tabs.first { $0.id == id }?.clearBellMark()
            noteTabUsed(id)
        }
        noteViewedTabSeen() // Seen only while Kite is active (`+AgentState`).
    }

    /// Routes `session`'s bell and input to `tab`; ignored once the tab shows another session (a restart).
    func wireBell(of session: any TerminalSession, in tab: TerminalTab) {
        let sessionID = session.id
        session.onBell = { [weak self, weak tab] in
            guard let self, let tab, tab.session?.id == sessionID else {
                return
            }
            tab.ringBell(visibility: bellVisibility(of: tab.id), reduceMotion: bellReduceMotion(), now: bellClock())
        }
        session.onUserInput = { [weak tab] in
            guard let tab, tab.session?.id == sessionID else {
                return
            }
            tab.clearBellMark()
        }
    }
}
