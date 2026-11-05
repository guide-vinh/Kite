import AppKit
import CoreKit
import Foundation
@testable import Kite
import os
import Testing

/// The per-project avatar colour override (brief 28b): set, Automatic, persisted per canonical path with stable names,
/// unknown names ignored, applied to the tiles, and High Contrast's darker fill for an overridden colour.
@MainActor
struct ProjectRailColorOverrideTests {
    /// Hash colour: violet (`ProjectRailViewModelTests.itemsFollowTheSourceOrder`).
    private static let kite = URL(filePath: "/projects/kite", directoryHint: .isDirectory)
    private static let web = URL(filePath: "/projects/maple-web", directoryHint: .isDirectory)
    private let settings = FakeSettingsStore()

    private func makeViewModel() -> ProjectRailViewModel {
        ProjectRailViewModel(
            source: FakeProjectRailSource([Self.kite, Self.web]), switcher: FakeProjectWindowSwitcher(),
            revealer: FakeFileRevealer(), pasteboard: FakePasteboardWriter(), opener: FakeProjectOpener(),
            settings: settings, announcer: FakeProjectRailAnnouncer(),
            logger: Logger(subsystem: "kite.tests", category: "ProjectRailColorOverrideTests")
        )
    }

    @Test func setAppliesToTheItemAndPersistsByPathKey() {
        let viewModel = makeViewModel()
        #expect(viewModel.items[0].avatar == .violet)
        viewModel.setAvatarColor(.fern, for: Self.kite)
        #expect(viewModel.avatarOverride(for: Self.kite) == .fern)
        #expect(viewModel.items.map(\.avatar) == [.fern, ProjectAvatarColor(path: Self.web)])
        let stored = settings.value(for: AppSettings.projectRailAvatarColors)
        #expect(stored.colors == ["/projects/kite": .fern])
        // A new view model (another launch) reads it; the key ignores a trailing "/" difference.
        let noSlash = URL(filePath: "/projects/kite", directoryHint: .notDirectory)
        #expect(makeViewModel().avatarOverride(for: noSlash) == .fern)
    }

    @Test func automaticRemovesTheEntry() {
        let viewModel = makeViewModel()
        viewModel.setAvatarColor(.teal, for: Self.kite)
        viewModel.setAvatarColor(.dusk, for: Self.web)
        viewModel.setAvatarColor(nil, for: Self.kite)
        #expect(viewModel.avatarOverride(for: Self.kite) == nil)
        #expect(viewModel.items[0].avatar == .violet)
        #expect(settings.value(for: AppSettings.projectRailAvatarColors).colors == ["/projects/maple-web": .dusk])
    }

    @Test func colorsEncodeByStableName() throws {
        let data = try JSONEncoder().encode(ProjectAvatarColor.graphite)
        #expect(String(decoding: data, as: UTF8.self) == "\"graphite\"")
        #expect(ProjectAvatarColor.allCases.map(\.name) == [
            "sky", "fern", "paper", "dusk", "violet", "teal", "graphite",
        ])
        let overrides = ProjectRailColorOverrides(["/a": .sky])
        let encoded = try JSONEncoder().encode(overrides)
        #expect(String(decoding: encoded, as: UTF8.self) == "{\"\\/a\":\"sky\"}")
    }

    @Test func decodesAFixedLiteralAndIgnoresUnknownNames() throws {
        let json = #"{"/projects/kite":"paper","/projects/old":"mauve","/projects/maple-web":"violet"}"#
        let overrides = try JSONDecoder().decode(ProjectRailColorOverrides.self, from: Data(json.utf8))
        #expect(overrides.colors == ["/projects/kite": .paper, "/projects/maple-web": .violet])
        #expect(overrides.color(for: URL(filePath: "/projects/old", directoryHint: .isDirectory)) == nil)
        #expect(ProjectAvatarColor(name: "mauve") == nil)
        #expect(throws: DecodingError.self) {
            try JSONDecoder().decode(ProjectAvatarColor.self, from: Data(#""mauve""#.utf8))
        }
    }

    /// High Contrast draws the overridden colour's darker variant (spec "Implementation deviations"): graphite
    /// #535863 instead of #5A5F6B.
    @Test func highContrastUsesTheOverriddenColoursDarkerFill() throws {
        let viewModel = makeViewModel()
        viewModel.setAvatarColor(.graphite, for: Self.kite)
        let avatar = viewModel.items[0].avatar
        #expect(avatar == .graphite)
        #expect(Palette(theme: .highContrast).avatar(avatar) == KiteTheme.color(
            .railAvatarGraphite,
            theme: .highContrast
        ))
        let highContrast = ContrastScope(theme: .highContrast, appearance: .aqua)
        let kiteSky = ContrastScope(theme: .kiteSky, appearance: .aqua)
        #expect(try UIContrastBackdrops.asset(avatar.assetName, highContrast).description == "#535863")
        #expect(try UIContrastBackdrops.asset(avatar.assetName, kiteSky).description == "#5A5F6B")
    }
}
