import AppKit
import Foundation
@testable import Kite
import SwiftUI
import Testing

/// Opt-in visual evidence (`KITE_SNAPSHOT_DIR`, see `SnapshotRenderer`), Floating Glass piece D: the Welcome window
/// (740 × 460) with five recent projects, one of them missing, as `fgD-welcome-<theme><variant>-<locale>-<light|dark>`:
/// Kite Sky on glass, Kite Sky with Reduce Transparency, High Contrast; English and Vietnamese. Fakes only.
@MainActor
struct WelcomeSnapshotTests {
    private struct Variant {
        let theme: ThemeID
        let suffix: String
        var reducesTransparency = false
    }

    private static let variants = [
        Variant(theme: .kiteSky, suffix: ""),
        Variant(theme: .kiteSky, suffix: "-reduce-transparency", reducesTransparency: true),
        Variant(theme: .highContrast, suffix: ""),
    ]

    /// The hosting content size: the window minus its title bar (as `RootView` sizes it; the frame is 740 × 460).
    private static let contentSize = NSSize(
        width: Layout.welcomeWindowWidth,
        height: Layout.contentFrameHeight(windowHeight: Layout.welcomeWindowHeight)
    )

    private let recents = ["Kite", "maple-web", "SwiftTerm", "kite-site", "api-gateway"].map {
        URL(filePath: "/Developer/\($0)", directoryHint: .isDirectory)
    }

    @Test(.enabled(if: SnapshotRenderer.isEnabled), arguments: ["en", "vi"])
    func welcomeWithRecents(language: String) async throws {
        let directory = try #require(try SnapshotRenderer.outputDirectory())
        for variant in Self.variants {
            for (name, appearance) in SnapshotRenderer.appearances {
                let window = await window(variant, appearance: appearance, language: language)
                let file = "fgD-welcome-\(variant.theme.rawValue)\(variant.suffix)-\(language)"
                try await SnapshotRenderer.render(window, name: file, appearance: name, in: directory)
                window.close()
            }
        }
    }

    private func window(_ variant: Variant, appearance: NSAppearance.Name, language: String) async -> NSWindow {
        let fixture = WorkspaceFixture()
        fixture.store.set(recents, for: AppSettings.recentProjects)
        fixture.store.set(variant.theme, for: AppSettings.appTheme)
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
        let settings = AppearanceSettingsViewModel(store: fixture.store, appearanceApplier: FakeAppearanceApplier())
        let view = WelcomeView(viewModel: picker)
            .ignoresSafeArea()
            .frame(width: Self.contentSize.width, height: Self.contentSize.height)
            .windowChrome(.welcome, title: picker.windowTitle)
            .environment(\.reducesTransparency, variant.reducesTransparency)
            .appTheme(settings)
            .environment(\.locale, Locale(identifier: language))
        return SnapshotRenderer.window(with: view, appearance: appearance, size: Self.contentSize)
    }
}
