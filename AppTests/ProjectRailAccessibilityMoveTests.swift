import Foundation
@testable import Kite
import os
import Testing

/// VoiceOver reordering (spec §5, brief 28b): Move Up / Move Down move the project, are offered only where it can
/// move, and announce its new position. (Persistence through the registry: `WorkspaceRegistryProjectRailTests`.)
@MainActor
struct ProjectRailAccessibilityMoveTests {
    private static let urls = ["Kite", "maple-web", "SwiftTerm"].map {
        URL(filePath: "/projects/\($0)", directoryHint: .isDirectory)
    }

    private let source = FakeProjectRailSource(urls)
    private let announcer = FakeProjectRailAnnouncer()

    private func makeViewModel() -> ProjectRailViewModel {
        ProjectRailViewModel(
            source: source, switcher: FakeProjectWindowSwitcher(), revealer: FakeFileRevealer(),
            pasteboard: FakePasteboardWriter(), opener: FakeProjectOpener(), settings: FakeSettingsStore(),
            announcer: announcer, logger: Logger(subsystem: "kite.tests", category: "ProjectRailAccessibilityMoveTests")
        )
    }

    @Test func moveDownAndUpMoveAndAnnounce() {
        let viewModel = makeViewModel()
        viewModel.accessibilityMove(Self.urls[0], by: 1)
        #expect(source.openProjectURLs == [Self.urls[1], Self.urls[0], Self.urls[2]])
        viewModel.accessibilityMove(Self.urls[2], by: -1)
        #expect(source.openProjectURLs == [Self.urls[1], Self.urls[2], Self.urls[0]])
        #expect(announcer.announcements == [
            ProjectRailViewModel.moveAnnouncement(name: "Kite", position: 2),
            ProjectRailViewModel.moveAnnouncement(name: "SwiftTerm", position: 2),
        ])
    }

    /// The actions are offered only where the project can move; a move past an end does nothing and says nothing.
    @Test func noActionsAtTheEnds() {
        let viewModel = makeViewModel()
        #expect(!viewModel.canMoveUp(Self.urls[0]) && viewModel.canMoveDown(Self.urls[0]))
        #expect(viewModel.canMoveUp(Self.urls[1]) && viewModel.canMoveDown(Self.urls[1]))
        #expect(viewModel.canMoveUp(Self.urls[2]) && !viewModel.canMoveDown(Self.urls[2]))
        viewModel.accessibilityMove(Self.urls[0], by: -1)
        viewModel.accessibilityMove(Self.urls[2], by: 1)
        #expect(source.openProjectURLs == Self.urls)
        #expect(announcer.announcements.isEmpty)
        source.openProjectURLs = [Self.urls[0]]
        #expect(!viewModel.canMoveUp(Self.urls[0]) && !viewModel.canMoveDown(Self.urls[0]))
    }

    @Test func announcementText() throws {
        let english = try LocalizationBundle.bundle(for: "en")
        let vietnamese = try LocalizationBundle.bundle(for: "vi")
        #expect(ProjectRailViewModel.moveAnnouncement(
            name: "Kite", position: 2, bundle: english, locale: Locale(identifier: "en")
        ) == "Moved Kite to position 2")
        #expect(ProjectRailViewModel.moveAnnouncement(
            name: "Kite", position: 2, bundle: vietnamese, locale: Locale(identifier: "vi")
        ) == "Đã chuyển Kite đến vị trí 2")
    }
}
