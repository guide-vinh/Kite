import AppKit
@testable import Kite
import SwiftUI
import Testing

/// G5-C review, through the real accessibility tree of hosted windows (fakes only): a worktree's child tile offers no
/// Move Up / Move Down action (it moves with its group) while its main repository's tile offers the one that moves;
/// the Changes pull-down is named "Changes shown" with the current choice as its value, in English and Vietnamese, and
/// its accessibility press still opens the menu.
@MainActor
@Suite(.serialized)
struct RailAndChangesFilterAccessibilityTests {
    private static let railWindowSize = NSSize(width: 300, height: 400)
    private static let menuWindowSize = NSSize(width: 320, height: 80)
    private static let pressSelector = "accessibilityPerformPress"

    @Test func aChildTileOffersNoMoveActions() async throws {
        let fixture = ProjectRailWorktreeFixture(expanded: false)
        await fixture.load()
        defer { fixture.stop() }
        let content = ProjectRailView(viewModel: fixture.rail, current: ProjectRailWorktreeFixture.harbor, errors: nil)
            .frame(width: fixture.rail.railWidth(at: EnvironmentValues().uiScale))
            .environment(\.worktreeActions, fixture.actions)
        let window = HostingWindowFactory.makeWindow(with: content, size: Self.railWindowSize)
        window.orderFront(nil)
        defer { window.close() }
        let moveUp = String(localized: "projectRail.menu.moveUp", table: "ProjectRail")
        let moveDown = String(localized: "projectRail.menu.moveDown", table: "ProjectRail")
        // Drawn order: harbor, its children ai-session-1 and fix-login, then atlas.
        let child = try #require(await AccessibilityElementFinder.element(labelled: "ai-session-1", in: window))
        let childActions = AccessibilityElementFinder.customActionNames(of: child)
        #expect(!childActions.isEmpty, "the child's other actions are there: \(childActions)")
        #expect(!childActions.contains(moveUp) && !childActions.contains(moveDown), "\(childActions)")
        let main = try #require(await AccessibilityElementFinder.element(labelled: "harbor", in: window))
        let mainActions = AccessibilityElementFinder.customActionNames(of: main)
        #expect(mainActions.contains(moveDown) && !mainActions.contains(moveUp), "\(mainActions)")
    }

    @Test(arguments: ["en", "vi"])
    func thePullDownIsNamedWithTheChoiceAsItsValue(language: String) async throws {
        let bundle = try LocalizationBundle.bundle(for: language)
        let locale = Locale(identifier: language)
        let (window, control) = try await hostedPullDown(locale: locale, bundle: bundle) { _ in }
        defer { window.close() }
        let choice = ChangesFilterText.title(.base, baseBranch: "main", bundle: bundle, locale: locale)
        #expect(AccessibilityElementFinder.value(of: control) == choice)
    }

    /// The accessibility press (VoiceOver's VO-Space) still opens the menu, and a pick there takes.
    @Test func thePressStillOpensTheMenu() async throws {
        let picked = CallRecorder<ChangesFilter>()
        let english = try LocalizationBundle.bundle(for: "en")
        let (window, control) = try await hostedPullDown(locale: Locale(identifier: "en"), bundle: english) {
            picked.record($0)
        }
        defer { window.close() }
        let probe = MenuTrackingProbe()
        probe.pick = ChangesFilterText.title(.all, baseBranch: "main", bundle: english)
        probe.start()
        let press = NSSelectorFromString(Self.pressSelector)
        #expect(control.responds(to: press), "it answers the press")
        _ = control.perform(press)
        #expect(await Poll.until { probe.openedAt != nil }, "the press opened the menu")
        probe.stop()
        #expect(await Poll.until { picked.values == [.all] }, "\(picked.values)")
    }

    /// The pull-down ("Against main" chosen) in its own window, and its element as an assistive app finds it: by the
    /// name "Changes shown" in `locale`'s language.
    private func hostedPullDown(
        locale: Locale, bundle: Bundle, select: @escaping (ChangesFilter) -> Void
    ) async throws -> (NSWindow, NSObject) {
        let content = ChangesFilterMenu(
            choices: [.all, .session, .base], selected: .base, baseBranch: "main", select: select
        )
        .environment(\.locale, locale)
        .environment(\.palette, Palette(theme: .kiteSky))
        let window = HostingWindowFactory.makeWindow(with: content, size: Self.menuWindowSize)
        window.orderFront(nil)
        let label = ChangesFilterText.label(bundle: bundle, locale: locale)
        guard let control = await AccessibilityElementFinder.element(labelled: label, in: window) else {
            window.close()
            throw AccessibilityElementMissing(label: label)
        }
        return (window, control)
    }
}

/// No element with this name was found in the hosted window's accessibility tree.
private struct AccessibilityElementMissing: Error, CustomStringConvertible {
    let label: String

    var description: String {
        "no accessibility element named \(label)"
    }
}
