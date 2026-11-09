import CoreKit
import Foundation
@testable import Kite
import os
import Testing

/// Piece D, Welcome (handoff item 11): a folder dropped on the Welcome window opens through the Open Folder… path
/// (validated, recorded in the recents, readable errors in the Welcome banner); only file URLs are accepted. The
/// recents show each project's rail avatar; the brand column shows the bundle's version.
@MainActor
struct WelcomeDropTests {
    private let store = FakeSettingsStore()
    private let folder = URL(filePath: "/projects/kite", directoryHint: .isDirectory)
    private let file = URL(filePath: "/projects/readme.md")
    private let missing = URL(filePath: "/projects/gone", directoryHint: .isDirectory)

    private func makeViewModel(version: AppVersion? = nil) -> ProjectPickerViewModel {
        ProjectPickerViewModel(
            store: store,
            picker: FakeFolderPicker(),
            validator: FakeFolderValidator(directories: [folder], files: [file]),
            appName: "KiteTest",
            logger: Logger(subsystem: "kite.tests", category: "WelcomeDropTests"),
            version: version
        )
    }

    @Test func candidateIsTheFirstFileURL() throws {
        let web = try #require(URL(string: "https://example.com/kite"))
        #expect(FolderDrop.candidate(from: [web, folder, file]) == folder)
        #expect(FolderDrop.candidate(from: [web]) == nil)
        #expect(FolderDrop.candidate(from: []) == nil)
    }

    @Test func droppedFolderOpensAndIsRecorded() async {
        let viewModel = makeViewModel()
        let result = await viewModel.openDropped([folder])
        #expect(result.accepted)
        #expect(result.project == Project(url: folder))
        #expect(store.value(for: AppSettings.recentProjects) == [folder])
        #expect(viewModel.error == nil)
    }

    @Test func droppedFileIsRefusedWithAReadableError() async throws {
        let viewModel = makeViewModel()
        let result = await viewModel.openDropped([file])
        #expect(result.accepted)
        #expect(result.project == nil)
        #expect(viewModel.error == .notADirectory(path: file.path(percentEncoded: false)))
        let message = try #require(viewModel.bannerMessage)
        #expect(message.contains("readme.md"))
        #expect(store.value(for: AppSettings.recentProjects) == [])
    }

    @Test func droppedMissingFolderReportsNotFound() async {
        let viewModel = makeViewModel()
        _ = await viewModel.openDropped([missing])
        #expect(viewModel.error == .notFound(path: missing.path(percentEncoded: false)))
    }

    @Test func dropWithoutAFileURLIsNotAccepted() async throws {
        let viewModel = makeViewModel()
        let web = try #require(URL(string: "https://example.com"))
        let result = await viewModel.openDropped([web])
        #expect(!result.accepted)
        #expect(viewModel.error == nil)
    }

    @Test func recentsCarryTheRailAvatarAndItsOverride() {
        let other = URL(filePath: "/projects/maple-web", directoryHint: .isDirectory)
        store.set([folder, other], for: AppSettings.recentProjects)
        var overrides = ProjectRailColorOverrides()
        overrides.setColor(.violet, for: other)
        store.set(overrides, for: AppSettings.projectRailAvatarColors)
        let items = makeViewModel().recentItems
        #expect(items.map(\.initials) == [ProjectInitials.make(from: "kite"), ProjectInitials.make(from: "maple-web")])
        #expect(items.first?.avatar == ProjectAvatarColor(path: folder))
        #expect(items.last?.avatar == .violet)
    }

    @Test func versionLineComesFromTheBundleValues() {
        #expect(makeViewModel().versionText() == nil)
        let text = makeViewModel(version: AppVersion(version: "0.6", build: "27")).versionText()
        #expect(text?.contains("0.6") == true)
        #expect(text?.contains("27") == true)
        #expect(AppVersion(version: "0.6", build: "").displayText().contains("0.6"))
    }

    /// Brief 37 item 1: the version line follows the language asked for, not the process's language.
    @Test(arguments: [
        ("vi", "27", "Phiên bản 0.6 (bản dựng 27)"), ("vi", "", "Phiên bản 0.6"),
        ("en", "27", "Version 0.6 (Build 27)"), ("en", "", "Version 0.6"),
    ])
    func versionLineFollowsTheLocale(language: String, build: String, expected: String) {
        let locale = Locale(identifier: language)
        let text = makeViewModel(version: AppVersion(version: "0.6", build: build))
            .versionText(bundle: LocalizedBundle.bundle(for: locale), locale: locale)
        #expect(text == expected)
    }
}
