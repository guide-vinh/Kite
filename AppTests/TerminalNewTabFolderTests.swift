import CoreKit
import Foundation
@testable import Kite
import Testing

/// New tabs open in (FR-TERM-29): ⌘T / "+" start in the project root, or in the selected tab's current folder (the
/// session's `shellWorkingDirectory()`, scripted on `FakeTerminalSession`), with the project root as the fallback for
/// every case where that folder is not usable. Open Terminal Here keeps its own folder. No file system access.
@MainActor
struct TerminalNewTabFolderTests {
    private let fixture = TerminalTestFixture()
    private let packages = URL(filePath: "/projects/kite/Packages", directoryHint: .isDirectory)
    private let outside = URL(filePath: "/elsewhere/notes", directoryHint: .isDirectory)

    /// An activated panel with one running tab whose shell reports `folder`; the setting set to `choice`.
    private func panel(
        choice: TerminalNewTabFolder, shellFolder: URL?, existing: Set<URL>, timeout: Duration = .seconds(1)
    ) async throws -> TerminalTabsViewModel {
        fixture.settings.set(choice, for: AppSettings.terminalNewTabFolder)
        await fixture.loader.load()
        let placement = fixture.newTabPlacement(existingFolders: existing, folderReadTimeout: timeout)
        let viewModel = fixture.makeViewModel(newTabPlacement: placement)
        await viewModel.activate()
        let first = try #require(fixture.session(of: viewModel.selectedTab))
        first.shellWorkingDirectoryResult = shellFolder
        return viewModel
    }

    /// ⌘T, then waits for the folder read; returns the new tab's configured folder.
    private func newTabFolder(in viewModel: TerminalTabsViewModel) async throws -> URL {
        let countBefore = viewModel.tabs.count
        viewModel.newTab()
        await viewModel.pendingNewTab?.value
        #expect(viewModel.tabs.count == countBefore + 1)
        #expect(viewModel.selectedTabID == viewModel.tabs.last?.id)
        let configuration = try #require(fixture.sessionProvider.configurations.last)
        return configuration.workingDirectory
    }

    @Test func defaultIsTheProjectFolder() {
        #expect(AppSettings.terminalNewTabFolder.defaultValue == .projectFolder)
        #expect(fixture.settings.value(for: AppSettings.terminalNewTabFolder) == .projectFolder)
    }

    @Test func projectFolderChoiceIgnoresTheSelectedTabsFolder() async throws {
        let viewModel = try await panel(choice: .projectFolder, shellFolder: packages, existing: [packages])
        #expect(try await newTabFolder(in: viewModel) == fixture.projectRoot)
        let first = try #require(fixture.sessionProvider.sessions.first)
        #expect(first.shellWorkingDirectoryReadCount == 0)
    }

    @Test func currentChoiceOpensInTheSelectedTabsFolder() async throws {
        let viewModel = try await panel(choice: .currentTabFolder, shellFolder: packages, existing: [packages])
        #expect(try await newTabFolder(in: viewModel) == packages)
    }

    @Test func currentChoiceAcceptsAFolderOutsideTheProject() async throws {
        let viewModel = try await panel(choice: .currentTabFolder, shellFolder: outside, existing: [outside])
        #expect(try await newTabFolder(in: viewModel) == outside)
    }

    @Test func currentChoiceFollowsTheSelectedTabNotTheFirst() async throws {
        let viewModel = try await panel(choice: .currentTabFolder, shellFolder: packages, existing: [packages, outside])
        _ = try await newTabFolder(in: viewModel) // second tab, selected
        let second = try #require(fixture.sessionProvider.sessions.last)
        second.shellWorkingDirectoryResult = outside
        #expect(try await newTabFolder(in: viewModel) == outside)
    }

    @Test func unknownFolderFallsBackToTheProjectRoot() async throws {
        let viewModel = try await panel(choice: .currentTabFolder, shellFolder: nil, existing: [])
        #expect(try await newTabFolder(in: viewModel) == fixture.projectRoot)
    }

    @Test func folderThatNoLongerExistsFallsBackToTheProjectRoot() async throws {
        let viewModel = try await panel(choice: .currentTabFolder, shellFolder: packages, existing: [])
        #expect(try await newTabFolder(in: viewModel) == fixture.projectRoot)
    }

    @Test func slowFolderReadFallsBackToTheProjectRoot() async throws {
        let viewModel = try await panel(
            choice: .currentTabFolder, shellFolder: packages, existing: [packages], timeout: .milliseconds(20)
        )
        let first = try #require(fixture.session(of: viewModel.selectedTab))
        first.shellWorkingDirectoryDelay = .seconds(5)
        #expect(try await newTabFolder(in: viewModel) == fixture.projectRoot)
    }

    @Test func exitedSelectedTabFallsBackToTheProjectRoot() async throws {
        let viewModel = try await panel(choice: .currentTabFolder, shellFolder: packages, existing: [packages])
        let first = try #require(fixture.session(of: viewModel.selectedTab))
        first.simulateExit(.exited(0))
        #expect(try await newTabFolder(in: viewModel) == fixture.projectRoot)
        #expect(first.shellWorkingDirectoryReadCount == 0)
    }

    @Test func noSelectedTabOpensInTheProjectRoot() async throws {
        let viewModel = try await panel(choice: .currentTabFolder, shellFolder: packages, existing: [packages])
        viewModel.closeSelectedTab()
        #expect(viewModel.selectedTab == nil)
        #expect(try await newTabFolder(in: viewModel) == fixture.projectRoot)
    }

    @Test func openTerminalHereKeepsItsFolder() async throws {
        let viewModel = try await panel(choice: .currentTabFolder, shellFolder: packages, existing: [packages, outside])
        viewModel.newTab(workingDirectory: outside)
        #expect(viewModel.pendingNewTab == nil)
        #expect(fixture.sessionProvider.configurations.last?.workingDirectory == outside)
        let first = try #require(fixture.sessionProvider.sessions.first)
        #expect(first.shellWorkingDirectoryReadCount == 0)
    }

    @Test func panelWithoutPlacementAlwaysUsesTheProjectRoot() async throws {
        fixture.settings.set(TerminalNewTabFolder.currentTabFolder, for: AppSettings.terminalNewTabFolder)
        let viewModel = await fixture.makeActivatedViewModel()
        let first = try #require(fixture.session(of: viewModel.selectedTab))
        first.shellWorkingDirectoryResult = packages
        #expect(try await newTabFolder(in: viewModel) == fixture.projectRoot)
    }

    @Test func noTabOpensAfterThePanelClosedDuringTheRead() async throws {
        let viewModel = try await panel(choice: .currentTabFolder, shellFolder: packages, existing: [packages])
        let first = try #require(fixture.session(of: viewModel.selectedTab))
        first.shellWorkingDirectoryDelay = .milliseconds(50)
        viewModel.newTab()
        viewModel.terminateAll()
        await viewModel.pendingNewTab?.value
        #expect(viewModel.tabs.isEmpty)
        #expect(fixture.sessionProvider.sessions.count == 1)
    }
}
