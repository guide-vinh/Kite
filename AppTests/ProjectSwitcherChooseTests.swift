import AppKit
@testable import Kite
import SwiftUI
import Testing

/// Both choose paths end to end through the real view model, never touching the user's recents: an open project through
/// the real rail and the real window switcher over two real windows, a recent one through the real picker over an
/// in-memory store and a real temporary folder.
@MainActor
struct ProjectSwitcherChooseTests {
    private typealias Fixture = ProjectSwitcherFixture

    @Test func anOpenProjectComesForwardAtTheSourcesFrameAndTheCardIsGone() async {
        let windows = AppKitProjectWindowSwitcher()
        let size = NSSize(width: 400, height: 300)
        let source = HostingWindowFactory.makeWindow(with: Color.clear, size: size)
        let target = HostingWindowFactory.makeWindow(with: Color.clear, size: size)
        defer {
            source.close()
            target.close()
        }
        source.setFrame(NSRect(x: 120, y: 140, width: 640, height: 480), display: false)
        target.setFrame(NSRect(x: 40, y: 60, width: 500, height: 360), display: false)
        windows.register(source, for: Fixture.kite)
        windows.register(target, for: Fixture.web)
        source.makeKeyAndOrderFront(nil)
        let opener = FakeProjectOpener()
        let rail = makeRail(open: [Fixture.kite, Fixture.web], windows: windows, opener: opener)
        let viewModel = ProjectSwitcherViewModel(
            source: ProjectSwitcherRailSource(rail: rail, opener: opener), rail: rail
        )
        viewModel.present(ProjectSwitcherContext(
            projectURL: Fixture.kite, errors: nil, presenter: FakeProjectPresenter()
        ))
        #expect(viewModel.selectedRow?.url == Fixture.web)
        viewModel.confirm()
        #expect(!viewModel.isPresented)
        #expect(target.frame == source.frame)
        #expect(target.isVisible)
        // A hosted test app is not the active app, so AppKit reports no key window then (as
        // `ProjectWindowSwitcherTests`).
        #expect(await Poll.until { target.isKeyWindow || !NSApp.isActive })
        #expect(await Poll.until {
            NSApp.orderedWindows.firstIndex(of: target) ?? .max < NSApp.orderedWindows.firstIndex(of: source) ?? .max
        })
    }

    @Test func aRecentProjectIsPresentedAndMovesToTheFrontOfTheRecents() async throws {
        let folder = FileManager.default.temporaryDirectory.resolvingSymlinksInPath()
            .appending(path: "KiteSwitcher-\(UUID().uuidString)", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer {
            // `try?`: a leftover temporary folder must not fail the test.
            try? FileManager.default.removeItem(at: folder)
        }
        let store = FakeSettingsStore()
        store.set([Fixture.gone, folder], for: AppSettings.recentProjects)
        let picker = ProjectPickerViewModel(
            store: store, picker: FakeFolderPicker(), validator: FileManagerFolderValidator(), appName: "Kite",
            logger: WorkspaceFixture.logger, restoresOpenProjects: false
        )
        let rail = makeRail(open: [Fixture.kite], windows: FakeProjectWindowSwitcher(), opener: picker, store: store)
        let viewModel = ProjectSwitcherViewModel(
            source: ProjectSwitcherRailSource(rail: rail, opener: picker), rail: rail
        )
        let presenter = FakeProjectPresenter()
        viewModel.present(ProjectSwitcherContext(
            projectURL: Fixture.kite, errors: WorkspaceErrorReporter(), presenter: presenter
        ))
        await viewModel.folderCheck?.value
        #expect(viewModel.rows.map(\.kind) == [.current, .missing, .recent], "the real check marked the gone folder")
        #expect(viewModel.selectedRow?.url == Fixture.gone)
        viewModel.moveSelection(by: 1)
        viewModel.confirm()
        #expect(!viewModel.isPresented)
        await viewModel.openTask?.value
        #expect(presenter.presented.map(\.lastPathComponent) == [folder.lastPathComponent])
        #expect(picker.recentURLs.first?.lastPathComponent == folder.lastPathComponent)
        #expect(picker.recentURLs.count == 2)
    }

    private func makeRail(
        open: [URL],
        windows: any ProjectWindowSwitching,
        opener: any ProjectOpening,
        store: FakeSettingsStore = FakeSettingsStore()
    ) -> ProjectRailViewModel {
        ProjectRailViewModel(
            source: FakeProjectRailSource(open), switcher: windows, revealer: FakeFileRevealer(),
            pasteboard: FakePasteboardWriter(), opener: opener, settings: store,
            announcer: FakeProjectRailAnnouncer(), logger: WorkspaceFixture.logger
        )
    }
}
