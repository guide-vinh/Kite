import AppKit
import CoreKit
@testable import Kite
import os
import Testing

/// ⌘` / ⇧⌘` Next / Previous Project (CMDBACKTICK): the key-code match, rail order with wrap-around, one project, the
/// keymap (both presets, no conflict, no longer reserved), the localized titles, the Window menu items and the
/// physical-key monitor (consumes only a key that switched, whatever character the layout puts on the key).
@MainActor
struct ProjectCycleTests {
    private static let alpha = URL(filePath: "/projects/alpha", directoryHint: .isDirectory)
    private static let beta = URL(filePath: "/projects/beta", directoryHint: .isDirectory)
    private static let gamma = URL(filePath: "/projects/gamma", directoryHint: .isDirectory)
    private static let next = Shortcut(key: "`", modifiers: [.command])
    private static let previous = Shortcut(key: "`", modifiers: [.shift, .command])
    /// `kVK_ISO_Section`, the ISO key left of "1"; not the grave key.
    private static let isoSectionKeyCode: UInt16 = 10

    private let source = FakeProjectRailSource([alpha, beta, gamma])
    private let switcher = FakeProjectWindowSwitcher()

    private func makeRail() -> ProjectRailViewModel {
        ProjectRailViewModel(
            source: source, switcher: switcher, revealer: FakeFileRevealer(), pasteboard: FakePasteboardWriter(),
            opener: FakeProjectOpener(), settings: FakeSettingsStore(), announcer: FakeProjectRailAnnouncer(),
            logger: Logger(subsystem: "kite.tests", category: "ProjectCycleTests"),
            sleep: { _ in }
        )
    }

    // MARK: Key code

    @Test func graveKeyWithCommandIsNextAndWithShiftCommandPrevious() {
        let grave = ProjectCycleDirection.graveKeyCode
        #expect(grave == 50)
        #expect(ProjectCycleDirection(keyCode: grave, modifiers: [.command]) == .next)
        #expect(ProjectCycleDirection(keyCode: grave, modifiers: [.command, .capsLock, .function]) == .next)
        #expect(ProjectCycleDirection(keyCode: grave, modifiers: [.shift, .command]) == .previous)
        #expect(ProjectCycleDirection(keyCode: grave, modifiers: [.option, .command]) == nil)
        #expect(ProjectCycleDirection(keyCode: grave, modifiers: [.control, .command]) == nil)
        #expect(ProjectCycleDirection(keyCode: grave, modifiers: [.control]) == nil)
        #expect(ProjectCycleDirection(keyCode: grave, modifiers: []) == nil)
        #expect(ProjectCycleDirection(keyCode: Self.isoSectionKeyCode, modifiers: [.command]) == nil)
    }

    // MARK: Order

    @Test func nextAndPreviousFollowTheRailAndWrapAround() {
        let urls = [Self.alpha, Self.beta, Self.gamma]
        #expect(ProjectCycleDirection.next.neighbor(of: Self.alpha, in: urls) == Self.beta)
        #expect(ProjectCycleDirection.next.neighbor(of: Self.gamma, in: urls) == Self.alpha)
        #expect(ProjectCycleDirection.previous.neighbor(of: Self.beta, in: urls) == Self.alpha)
        #expect(ProjectCycleDirection.previous.neighbor(of: Self.alpha, in: urls) == Self.gamma)
        #expect(ProjectCycleDirection.next.neighbor(of: Self.alpha, in: [Self.alpha, Self.beta]) == Self.beta)
        #expect(ProjectCycleDirection.previous.neighbor(of: Self.alpha, in: [Self.alpha, Self.beta]) == Self.beta)
    }

    @Test func oneProjectOrAnUnknownCurrentGoesNowhere() {
        #expect(ProjectCycleDirection.next.neighbor(of: Self.alpha, in: [Self.alpha]) == nil)
        #expect(ProjectCycleDirection.previous.neighbor(of: Self.alpha, in: [Self.alpha]) == nil)
        #expect(ProjectCycleDirection.next.neighbor(of: Self.alpha, in: []) == nil)
        #expect(ProjectCycleDirection.next.neighbor(of: Self.alpha, in: [Self.beta, Self.gamma]) == nil)
    }

    @Test func theRailSwitchesInRailOrderAndFollowsReorders() {
        let rail = makeRail()
        #expect(rail.goToAdjacentProject(.next, from: Self.alpha))
        #expect(rail.goToAdjacentProject(.next, from: Self.gamma))
        #expect(rail.goToAdjacentProject(.previous, from: Self.alpha))
        source.openProjectURLs = [Self.gamma, Self.alpha, Self.beta]
        #expect(rail.goToAdjacentProject(.next, from: Self.alpha))
        #expect(switcher.switches == [
            .init(target: Self.beta, source: Self.alpha),
            .init(target: Self.alpha, source: Self.gamma),
            .init(target: Self.gamma, source: Self.alpha),
            .init(target: Self.beta, source: Self.alpha),
        ])
    }

    @Test func theRailDoesNothingWithOneProject() {
        source.openProjectURLs = [Self.alpha]
        let rail = makeRail()
        #expect(!rail.goToAdjacentProject(.next, from: Self.alpha))
        #expect(!rail.goToAdjacentProject(.previous, from: Self.alpha))
        #expect(rail.adjacentProjectURL(.next, from: Self.alpha) == nil)
        #expect(switcher.switches.isEmpty)
    }

    // MARK: Keymap

    @Test(arguments: KeymapPreset.allCases)
    func commandBacktickInBothPresetsWithoutConflict(preset: KeymapPreset) {
        let keymap = ShortcutRegistry.keymap(for: preset)
        #expect(keymap.shortcut(for: .nextProject) == Self.next)
        #expect(keymap.shortcut(for: .previousProject) == Self.previous)
        #expect(ShortcutRegistry.context(of: .nextProject) == .global)
        #expect(ShortcutRegistry.context(of: .previousProject) == .global)
        #expect(keymap.bindings.filter { $0.shortcut == Self.next }.map(\.action) == [.nextProject])
        #expect(keymap.bindings.filter { $0.shortcut == Self.previous }.map(\.action) == [.previousProject])
        #expect(!ShortcutRegistry.reservedSystemShortcuts.contains(Self.next))
        #expect(!ShortcutRegistry.reservedSystemShortcuts.contains(Self.previous))
        #expect(keymap.conflicts().isEmpty)
    }

    @Test func titlesAreLocalized() throws {
        let english = try LocalizationBundle.bundle(for: "en")
        let vietnamese = try LocalizationBundle.bundle(for: "vi")
        #expect(ShortcutAction.nextProject.title(bundle: english) == "Next Project")
        #expect(ShortcutAction.previousProject.title(bundle: english) == "Previous Project")
        #expect(ShortcutAction.nextProject.title(bundle: vietnamese) == "Dự án tiếp theo")
        #expect(ShortcutAction.previousProject.title(bundle: vietnamese) == "Dự án trước")
    }

    /// One Window menu item each, after Go to Project 9 (Coordinator, Switch Project… and Go to Project keep their
    /// order), Previous right after Next, disabled without a project window. Not pinned to the index right after
    /// Go to Project 9: SwiftUI may rebuild the menu's dynamic items during the full suite.
    @Test func eachKeyHasOneMenuItemAfterGoToProjectNine() async throws {
        let goToNine = try #require(try await MainMenuProbe.items(key: "9", modifiers: [.option, .command]).first)
        let menu = try #require(goToNine.menu)
        var indices: [Int] = []
        for (shortcut, action) in [
            (Self.next, ShortcutAction.nextProject), (Self.previous, ShortcutAction.previousProject),
        ] {
            let items = try await MainMenuProbe.items(for: shortcut)
            #expect(items.count == 1, "\(items.map(\.title))")
            let item = try #require(items.first)
            #expect(item.title == action.title())
            #expect(item.menu === menu)
            indices.append(menu.index(of: item))
            #expect(try !MainMenuProbe.upToDateItem(for: shortcut).isEnabled)
        }
        let titles = menu.items.map(\.title)
        #expect(indices.allSatisfy { $0 > menu.index(of: goToNine) }, "\(titles)")
        #expect(indices.last == indices.first.map { $0 + 1 }, "\(titles)")
    }

    // MARK: The monitor

    private static func keyDown(
        characters: String, modifiers: NSEvent.ModifierFlags, keyCode: UInt16 = ProjectCycleDirection.graveKeyCode
    ) throws -> NSEvent {
        try #require(NSEvent.keyEvent(
            with: .keyDown, location: .zero, modifierFlags: modifiers,
            timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: 0, context: nil,
            characters: characters, charactersIgnoringModifiers: characters, isARepeat: false, keyCode: keyCode
        ))
    }

    @Test func theMonitorMatchesThePhysicalKeyWhateverItsCharacter() throws {
        let installer = FakeEventMonitorInstaller()
        var directions: [ProjectCycleDirection] = []
        let monitor = ProjectCycleKeyMonitor(installer: installer, keymap: { Self.classic }) { directions.append($0)
            return true
        }
        monitor.install()
        monitor.install()
        #expect(installer.installCount == 1)
        #expect(installer.mask == .keyDown)
        let handler = try #require(installer.handler)
        // US "`", the Vietnamese layout's "₫" on the same key, and Shift's "~".
        #expect(try handler(Self.keyDown(characters: "`", modifiers: [.command])) == nil)
        #expect(try handler(Self.keyDown(characters: "₫", modifiers: [.command])) == nil)
        #expect(try handler(Self.keyDown(characters: "~", modifiers: [.shift, .command])) == nil)
        #expect(directions == [.next, .next, .previous])
        monitor.remove()
        #expect(installer.removeCount == 1)
        #expect(!monitor.isInstalled)
    }

    @Test func theMonitorPassesOnEverythingElse() throws {
        let installer = FakeEventMonitorInstaller()
        var calls = 0
        let monitor = ProjectCycleKeyMonitor(installer: installer, keymap: { Self.classic }) { _ in
            calls += 1
            return false // One project, or no project window key.
        }
        monitor.install()
        let handler = try #require(installer.handler)
        let unswitched = try Self.keyDown(characters: "`", modifiers: [.command])
        #expect(handler(unswitched) === unswitched)
        let plain = try Self.keyDown(characters: "`", modifiers: [])
        #expect(handler(plain) === plain)
        let otherKey = try Self.keyDown(characters: "`", modifiers: [.command], keyCode: Self.isoSectionKeyCode)
        #expect(handler(otherKey) === otherKey)
        #expect(calls == 1)
    }

    private static let classic = ShortcutRegistry.keymap(for: .kiteClassic)

    /// A keymap whose Next / Previous Project are `next` / `previous` (`nil`: unbound).
    private static func keymap(next: Shortcut?, previous: Shortcut?) -> Keymap {
        let others = classic.bindings.filter { $0.action != .nextProject && $0.action != .previousProject }
        let rebound = [(ShortcutAction.nextProject, next), (.previousProject, previous)].compactMap { action, key in
            key.map { ShortcutBinding(action: action, shortcut: $0, context: .global) }
        }
        return Keymap(preset: .kiteClassic, bindings: others + rebound)
    }

    @Test func theMonitorFollowsARebindingAndAnUnboundKey() throws {
        let installer = FakeEventMonitorInstaller()
        var directions: [ProjectCycleDirection] = []
        let current = KeymapBox(Self.keymap(next: Shortcut(key: "`", modifiers: [.option, .command]), previous: nil))
        let monitor = ProjectCycleKeyMonitor(installer: installer, keymap: { current.keymap }) { directions.append($0)
            return true
        }
        monitor.install()
        let handler = try #require(installer.handler)
        let commandGrave = try Self.keyDown(characters: "`", modifiers: [.command])
        let shiftCommandGrave = try Self.keyDown(characters: "~", modifiers: [.shift, .command])
        #expect(handler(commandGrave) === commandGrave, "⌘` is no longer bound")
        #expect(handler(shiftCommandGrave) === shiftCommandGrave, "Previous Project is unbound")
        #expect(try handler(Self.keyDown(characters: "`", modifiers: [.option, .command])) == nil)
        #expect(directions == [.next])

        current.keymap = Self.keymap(next: Shortcut(key: "j", modifiers: [.command]), previous: nil)
        #expect(handler(commandGrave) === commandGrave, "another key is the menu item's, not the monitor's")
        current.keymap = Self.classic
        #expect(handler(commandGrave) == nil, "the keymap is read at each key")
        #expect(directions == [.next, .next])
    }
}

/// The keymap a monitor test changes between keys.
@MainActor
private final class KeymapBox {
    var keymap: Keymap

    init(_ keymap: Keymap) {
        self.keymap = keymap
    }
}
