import AppKit
import CoreKit
import Foundation
@testable import Kite
import SwiftUI
import Testing

/// The popup and Welcome surfaces of `TextSizeSnapshotTests`.
extension TextSizeSnapshotTests {
    /// Search Everywhere's All tab with "view" typed (files, actions and settings under their headers).
    func searchEverywhere(_ target: Target) async throws -> NSBitmapImageRep? {
        let (size, appearance, snapshot) = target
        let context = AppEnvironment(
            processEnvironment: [LaunchEnvironment.underTestKey: LaunchEnvironment.enabledValue]
        ).searchEverywhere
        let project = try SearchSnapshotProject()
        defer { project.remove() }
        let workspace = await project.makeWorkspace(searchEverywhere: context)
        let window = SnapshotRenderer.window(
            with: ProjectWindowContent(viewModel: workspace).appTheme(Self.theme(size)),
            appearance: appearance
        )
        defer { window.close() }
        #expect(await Poll.until { workspace.fileIndex.isReady })
        workspace.showSearchEverywhere(.all)
        workspace.searchEverywhere.query = "view"
        await workspace.quickOpen.searchTask?.value
        try await Task.sleep(for: SnapshotRenderer.settleTime)
        let image = try await SnapshotRenderer.capture(window, snapshot: snapshot)
        workspace.close()
        return image
    }

    /// The Find in Files popup searching "viewModel" with Match Case and both globs, the fifth line selected (as
    /// `FindInFilesPopupSnapshotTests`).
    func findInFiles(_ target: Target) async throws -> NSBitmapImageRep? {
        let (size, appearance, snapshot) = target
        let project = try FindPopupSnapshotProject()
        defer { project.remove() }
        let workspace = await project.makeWorkspace()
        let window = SnapshotRenderer.window(
            with: ProjectWindowContent(viewModel: workspace).appTheme(Self.theme(size)),
            appearance: appearance, size: Self.findWindowSize
        )
        defer { window.close() }
        workspace.showFindInFiles()
        let find = workspace.findInFiles
        find.isCaseSensitive = true
        find.showsFilters = true
        find.includeText = "*.swift"
        find.excludeText = "*Tests.swift"
        find.query = "viewModel"
        await find.searchNow().value
        #expect(find.matchCount == 11)
        find.moveSelection(by: 4)
        let preview = workspace.findPopup.preview
        #expect(await Poll.until {
            if case .excerpt = preview.state {
                true
            } else {
                false
            }
        })
        let image = try await SnapshotRenderer.capture(window, snapshot: snapshot)
        workspace.close()
        return image
    }

    /// The Welcome window with five recent projects, one of them missing, at its scaled content size.
    func welcome(_ target: Target) async throws -> NSBitmapImageRep? {
        let (size, appearance, snapshot) = target
        let recents = ["Kite", "maple-web", "SwiftTerm", "kite-site", "api-gateway"].map {
            URL(filePath: "/Developer/\($0)", directoryHint: .isDirectory)
        }
        let fixture = WorkspaceFixture()
        fixture.store.set(recents, for: AppSettings.recentProjects)
        let picker = ProjectPickerViewModel(
            store: fixture.store,
            picker: FakeFolderPicker(),
            validator: FakeFolderValidator(directories: Set(recents.dropLast())),
            appName: "Kite",
            logger: WorkspaceFixture.logger,
            restoresOpenProjects: false,
            version: AppVersion(version: "0.6", build: "27")
        )
        await picker.refreshAvailability()
        let scale = size.scale
        let contentSize = NSSize(
            width: scale.length(Layout.welcomeWindowWidth),
            height: Layout.contentFrameHeight(windowHeight: scale.length(Layout.welcomeWindowHeight))
        )
        let view = WelcomeView(viewModel: picker, showsDropRing: false)
            .ignoresSafeArea()
            .frame(width: contentSize.width, height: contentSize.height)
            .windowChrome(.welcome, title: picker.windowTitle)
            .appTheme(Self.theme(size, store: fixture.store))
            .environment(\.locale, Locale(identifier: "en"))
        let window = SnapshotRenderer.window(with: view, appearance: appearance, size: contentSize)
        defer { window.close() }
        return try await SnapshotRenderer.capture(window, snapshot: snapshot)
    }
}
