import AppKit
import Foundation
@testable import Kite
import SwiftUI
import Testing

/// Opt-in visual evidence (`KITE_SNAPSHOT_DIR`, see `SnapshotRenderer`), step SFO: the Welcome window with the banner
/// of a single file that needs a project (`FileOpenError.needsProject`, FR-PRJ-11), reached the way the router reports
/// it (`ProjectPickerViewModel.report(.file(_:))`), as `welcome-file-needs-project-<locale>-<size>-<light|dark>`.
/// The reduced matrix keeps English, Medium, light and Vietnamese, Extra Large, dark. The file is `notes.txt` in the
/// home folder, shown abbreviated (`~/notes.txt`), so no user path is in the image. Fakes only.
@MainActor
@Suite(.tags(.rendering), .runsRendering)
struct WelcomeFileBannerSnapshotTests {
    nonisolated static let languages = ["en", "vi"]
    nonisolated static let sizes: [UITextSize] = [.medium, .extraLarge]

    private let recents = ["Kite", "maple-web", "SwiftTerm"].map {
        URL(filePath: "/Developer/\($0)", directoryHint: .isDirectory)
    }

    /// A file directly in the home folder: too broad a folder to open as its project.
    private static var homeFile: String {
        FileManager.default.homeDirectoryForCurrentUser.appending(path: "notes.txt").path(percentEncoded: false)
    }

    @Test(
        .enabled(if: SnapshotRenderer.isEnabled),
        arguments: RenderMatrix(suite: WelcomeFileBannerSnapshotTests.self)
            .pairs(WelcomeFileBannerSnapshotTests.sizes, WelcomeFileBannerSnapshotTests.languages)
    )
    func needsProjectBanner(size: UITextSize, language: String) async throws {
        let directory = try #require(try SnapshotRenderer.outputDirectory())
        let matrix = RenderMatrix(suite: Self.self)
            .with(size: size, in: Self.sizes, language: language, in: Self.languages)
        for (name, appearance) in matrix.appearances() {
            let window = await window(size: size, appearance: appearance, language: language)
            let file = "welcome-file-needs-project-\(language)-\(size.rawValue)"
            try await SnapshotRenderer.render(window, name: file, appearance: name, in: directory)
            window.close()
        }
    }

    private func window(size: UITextSize, appearance: NSAppearance.Name, language: String) async -> NSWindow {
        let fixture = WorkspaceFixture()
        fixture.store.set(recents, for: AppSettings.recentProjects)
        let picker = ProjectPickerViewModel(
            store: fixture.store,
            picker: FakeFolderPicker(),
            validator: FakeFolderValidator(directories: Set(recents)),
            appName: "Kite",
            logger: WorkspaceFixture.logger,
            restoresOpenProjects: false,
            version: AppVersion(version: "0.6", build: "27")
        )
        await picker.refreshAvailability()
        picker.report(.file(.needsProject(path: Self.homeFile)))
        let scale = size.scale
        let contentSize = NSSize(
            width: scale.length(Layout.welcomeWindowWidth),
            height: Layout.contentFrameHeight(windowHeight: scale.length(Layout.welcomeWindowHeight))
        )
        let view = WelcomeView(viewModel: picker, showsDropRing: false)
            .ignoresSafeArea()
            .frame(width: contentSize.width, height: contentSize.height)
            .windowChrome(.welcome, title: picker.windowTitle)
            .appTheme(TextSizeSnapshotTests.theme(size, store: fixture.store))
            .environment(\.locale, Locale(identifier: language))
        return SnapshotRenderer.window(with: view, appearance: appearance, size: contentSize)
    }
}
