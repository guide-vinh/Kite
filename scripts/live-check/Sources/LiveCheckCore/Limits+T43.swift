import CoreGraphics
import Foundation

/// Counts and sizes of the step 43 checks (app values copied with their source named).
public extension Limits {
    /// 43.2, 43.5: the number of terminal tabs.
    static let t43TabCount = 3
    /// 43.5: the tab that is selected before the quit (the second).
    static let t43SelectedTab = 1
    /// 43.6: the middle tab selected after the last one (hidden pills on both sides at the narrowest window).
    static let t43MiddleTab = 3
    /// 43.8: `Layout.windowButtonsPanelGap` (= `Layout.titlebarNameGap`): the least gap after the zoom button.
    static let t43ZoomPanelGap: CGFloat = 12
    /// 43.8: presses of View > Tool Windows > Files to hide (or show) the sidebar: shown → focused → hidden.
    static let t43SidebarTogglePresses = 3
    /// 43.7: when no banner shows, the project window's texts longer than this are reported (messages, not labels),
    /// at most `t43SeenTexts` of them.
    static let t43ShortTextLength = 20
    static let t43SeenTexts = 3
    /// 43.9: files changed in the fixture, so the tooltip says "1 uncommitted change".
    static let t43ChangedFiles = 1
}
