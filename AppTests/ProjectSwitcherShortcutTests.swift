import AppKit
@testable import Kite
import Testing

/// ⌃⌘P "Switch Project…": the same key in both presets, no conflict, not reserved, exactly one main-menu item in the
/// Window menu directly above Go to Project (the terminal declines the key: `TerminalProjectKeyEquivalentTests`), and
/// the opener's guards.
@MainActor
struct ProjectSwitcherShortcutTests {
    private static let key = Shortcut(key: "p", modifiers: [.control, .command])

    @Test(arguments: KeymapPreset.allCases)
    func controlCommandPInBothPresets(preset: KeymapPreset) {
        let keymap = ShortcutRegistry.keymap(for: preset)
        #expect(keymap.shortcut(for: .switchProject) == Self.key)
        #expect(ShortcutRegistry.context(of: .switchProject) == .global)
        #expect(keymap.bindings.filter { $0.shortcut == Self.key }.map(\.action) == [.switchProject])
        #expect(keymap.conflicts().isEmpty)
        #expect(!ShortcutRegistry.reservedSystemShortcuts.contains(Self.key))
    }

    @Test func titleIsLocalized() throws {
        let english = try LocalizationBundle.bundle(for: "en")
        let vietnamese = try LocalizationBundle.bundle(for: "vi")
        #expect(ShortcutAction.switchProject.title(bundle: english) == "Switch Project…")
        #expect(ShortcutAction.switchProject.title(bundle: vietnamese) == "Chuyển dự án…")
    }

    @Test func exactlyOneMenuItemSitsDirectlyAboveGoToProject() async throws {
        let items = try await MainMenuProbe.items(for: Self.key)
        #expect(items.count == 1, "\(items.map(\.title))")
        let item = try #require(items.first)
        #expect(item.title == ShortcutAction.switchProject.title())
        let menu = try #require(item.menu)
        let goToProject = try #require(try await MainMenuProbe.items(key: "1", modifiers: [.option, .command]).first)
        #expect(goToProject.menu === menu)
        #expect(menu.index(of: item) + 1 == menu.index(of: goToProject))
    }

    @Test func theMenuItemIsDisabledWithoutAProjectWindow() throws {
        let item = try MainMenuProbe.upToDateItem(for: Self.key)
        #expect(!item.isEnabled)
    }

    /// Search Everywhere's Actions tab reads the real menu, so it lists the item by itself; running it closes that card
    /// first (`ProjectSwitcherCardsTests`) and the item acts on the window that was key.
    @Test func searchEverywhereListsTheItem() async throws {
        _ = try await MainMenuProbe.items(for: Self.key)
        let provider = AppEnvironment(
            processEnvironment: [LaunchEnvironment.underTestKey: LaunchEnvironment.enabledValue]
        ).searchEverywhere.actions
        let title = ShortcutAction.switchProject.title()
        let entries = provider.actions().filter { $0.title == title }
        #expect(entries.count == 1)
        #expect(entries.first?.shortcutText == Self.key.displayText())
    }

    // MARK: The opener

    private func hosted() async throws -> ProjectSwitcherWindow {
        let hosted = try await ProjectSwitcherWindow.make()
        let window = hosted.window
        hosted.workspace.hostsWindow = { $0 == ObjectIdentifier(window) }
        return hosted
    }

    private func opener(
        _ hosted: ProjectSwitcherWindow,
        key: NSWindow?,
        modal: NSWindow? = nil
    ) -> ProjectSwitcherOpener {
        ProjectSwitcherOpener(switcher: hosted.viewModel, keyWindow: { key }, modalWindow: { modal })
    }

    @Test func theKeyOpensAndClosesTheCard() async throws {
        let hosted = try await hosted()
        let opener = opener(hosted, key: hosted.window)
        #expect(opener.toggle(in: hosted.workspace, presenter: hosted.fixture.presenter))
        #expect(hosted.viewModel.isPresented(in: SnapshotProject.root))
        #expect(opener.toggle(in: hosted.workspace, presenter: hosted.fixture.presenter))
        #expect(!hosted.viewModel.isPresented)
        await hosted.close()
    }

    @Test func neverOverAnAppModalWindowOrASheet() async throws {
        let hosted = try await hosted()
        let other = NSWindow(contentRect: .zero, styleMask: .titled, backing: .buffered, defer: true)
        other.isReleasedWhenClosed = false
        defer { other.close() }
        #expect(!opener(hosted, key: hosted.window, modal: other)
            .toggle(in: hosted.workspace, presenter: hosted.fixture.presenter))
        #expect(
            !opener(hosted, key: other).toggle(in: hosted.workspace, presenter: hosted.fixture.presenter),
            "a sheet is key"
        )
        #expect(!opener(hosted, key: nil).toggle(in: hosted.workspace, presenter: hosted.fixture.presenter))
        #expect(!hosted.viewModel.isPresented)
        await hosted.close()
    }

    /// Review A m5: the rail's "+N" opens the card through the same opener, and never closes it.
    @Test func theRailsMoreButtonOnlyOpensTheCard() async throws {
        let hosted = try await hosted()
        let opener = opener(hosted, key: hosted.window)
        #expect(opener.present(in: hosted.workspace, presenter: hosted.fixture.presenter))
        #expect(hosted.viewModel.isPresented(in: SnapshotProject.root))
        #expect(!opener.present(in: hosted.workspace, presenter: hosted.fixture.presenter))
        #expect(hosted.viewModel.isPresented(in: SnapshotProject.root), "a second click keeps it open")
        await hosted.close()
    }

    /// Review A m5: "+N" checked nothing but git before; now no modal window, no sheet and the key window.
    @Test func theRailsMoreButtonNeverOpensOverAModalWindowOrASheet() async throws {
        let hosted = try await hosted()
        let other = NSWindow(contentRect: .zero, styleMask: .titled, backing: .buffered, defer: true)
        other.isReleasedWhenClosed = false
        defer { other.close() }
        let presenter = hosted.fixture.presenter
        #expect(!opener(hosted, key: hosted.window, modal: other).present(in: hosted.workspace, presenter: presenter))
        #expect(!opener(hosted, key: other).present(in: hosted.workspace, presenter: presenter), "a sheet is key")
        #expect(!hosted.viewModel.isPresented)
        await hosted.close()
    }
}
