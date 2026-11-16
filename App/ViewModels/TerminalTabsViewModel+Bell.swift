import CoreKit
import Foundation
import TerminalKit

/// The terminal bell (Q10): one path for both engines (`TerminalSession.onBell` / `onUserInput`) into each tab's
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

    /// Called with whether this project is shown in a window on screen: the window is on screen and the project is its
    /// active one (switching back to the project is one way a tab comes into view).
    func setWindowOnScreen(_ isOnScreen: Bool) {
        isWindowOnScreen = isOnScreen
        updateViewedTab()
    }

    /// How much of tab `id` the user can see right now.
    func bellVisibility(of id: UUID) -> TerminalBellVisibility {
        guard isPanelShown, isWindowOnScreen else {
            return .hidden
        }
        return id == selectedTabID ? .inView : .stripVisible
    }

    /// Recomputes the tab in view; a tab that comes into view loses its mark. Every way in goes through here: click and
    /// shortcut (`select`), the tab beside a closed one (`closeTab`), the panel shown again and the window back on
    /// screen (the setters above).
    func updateViewedTab() {
        let viewed = isPanelShown && isWindowOnScreen ? selectedTabID : nil
        guard viewed != viewedTabID else {
            return
        }
        viewedTabID = viewed
        if let viewed {
            tabs.first { $0.id == viewed }?.clearBellMark()
            noteViewedTabSeen() // Seen only while Kite is active (`+AgentState`).
        }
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
