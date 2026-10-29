import AppKit
import Foundation
@testable import Kite
import SwiftUI
import Testing

/// Opt-in visual evidence (`KITE_SNAPSHOT_DIR`, see `SnapshotRenderer`): the Welcome window with recent projects,
/// one of them missing, light and dark. Fakes only.
@MainActor
struct WelcomeSnapshotTests {
    private let recents = ["Kite", "SwiftTerm", "dotfiles", "Prototype"].map {
        URL(filePath: "/Developer/\($0)", directoryHint: .isDirectory)
    }

    @Test func welcomeWithRecents() async throws {
        guard let directory = try SnapshotRenderer.outputDirectory() else {
            return // Opt-in only.
        }
        for (name, appearance) in SnapshotRenderer.appearances {
            let fixture = WorkspaceFixture()
            fixture.store.set(recents, for: AppSettings.recentProjects)
            let picker = ProjectPickerViewModel(
                store: fixture.store,
                picker: FakeFolderPicker(),
                validator: FakeFolderValidator(directories: Set(recents.dropLast())),
                appName: "Kite",
                logger: WorkspaceFixture.logger,
                icons: FileIconStore(provider: WorkspaceFileIconProvider()),
                restoresLastProject: false,
                makeWorkspace: { fixture.makeWorkspace(project: $0.url) }
            )
            await picker.refreshAvailability()
            let window = SnapshotRenderer.window(with: RootView(viewModel: picker), appearance: appearance)
            try await SnapshotRenderer.render(window, name: "welcome", appearance: name, in: directory)
            window.close()
        }
    }
}
