import CoreKit
import Foundation
@testable import Kite
import os

/// A real `ProjectSwitcherViewModel` over a scripted source and a real rail with fake services: Kite (current), web and
/// term open in that rail order, two recents, one of them `gone`.
@MainActor
struct ProjectSwitcherFixture {
    static let kite = url("Kite")
    static let web = url("maple-web")
    static let term = url("SwiftTerm")
    static let site = url("kite-site")
    static let gone = url("old-api")

    static func url(_ name: String) -> URL {
        URL(filePath: "/Developer/\(name)", directoryHint: .isDirectory)
    }

    static func item(_ url: URL, branch: String? = nil, changes: Int = 0) -> ProjectRailItem {
        ProjectRailItem(
            url: url, snapshot: ProjectRailSnapshot(branch: branch, changedFileCount: changes), terminal: .idle
        )
    }

    let source: FakeProjectSwitcherSource
    let windows = FakeProjectWindowSwitcher()
    let opener = FakeProjectOpener()
    let presenter = FakeProjectPresenter()
    let errors = WorkspaceErrorReporter()
    let rail: ProjectRailViewModel
    let viewModel: ProjectSwitcherViewModel

    init(
        open: [URL] = [kite, web, term],
        recents: [RecentProjectItem] = [
            RecentProjectItem(url: site, isAvailable: true), RecentProjectItem(url: gone, isAvailable: false),
        ]
    ) {
        source = FakeProjectSwitcherSource(open: open.map { Self.item($0) }, recents: recents)
        rail = ProjectRailViewModel(
            source: FakeProjectRailSource(open), switcher: windows, revealer: FakeFileRevealer(),
            pasteboard: FakePasteboardWriter(), opener: opener, settings: FakeSettingsStore(),
            announcer: FakeProjectRailAnnouncer(),
            logger: Logger(subsystem: "kite.tests", category: "ProjectSwitcherFixture")
        )
        viewModel = ProjectSwitcherViewModel(source: source, rail: rail)
    }

    func context(_ url: URL = kite, closeOtherCards: @escaping @MainActor () -> Void = {}) -> ProjectSwitcherContext {
        ProjectSwitcherContext(
            projectURL: url, errors: errors, presenter: presenter, closeOtherCards: closeOtherCards
        )
    }

    /// The names of the rows, in list order.
    var names: [String] {
        viewModel.rows.map(\.name)
    }
}
