import CoreKit
import Foundation
@testable import Kite

/// Fake terminal sessions for snapshots (their views are blank: no real shell output is drawn).
@MainActor
enum SnapshotSessions {
    /// The design's three tab titles.
    static let threeTabTitles = ["zsh — Kite", "zsh — Packages", "zsh"]

    /// Three sessions titled like the design's tabs.
    static func threeTabs() -> [FakeTerminalSession] {
        threeTabTitles.map { FakeTerminalSession(title: $0) }
    }

    /// Waits for the panel's first tab, then opens tabs until there are `count`, and selects the first.
    static func openTabs(_ count: Int, in terminal: TerminalTabsViewModel) async {
        _ = await Poll.until { !terminal.tabs.isEmpty }
        while terminal.tabs.count < count {
            terminal.newTab()
        }
        if let first = terminal.tabs.first {
            terminal.select(id: first.id)
        }
    }
}
