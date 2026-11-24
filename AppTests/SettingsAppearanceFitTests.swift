import AppKit
@testable import Kite
import SwiftUI
import Testing

/// Brief 28 fix round 1: the default Settings pane (Appearance) shows its last row ("Sidebar text size (relative)")
/// whole without scrolling, at Medium and at Extra Large, in English and in Vietnamese. The real `SettingsView` is
/// hosted at the Settings window's size (as `TextSizeSnapshotTests` hosts it) and the pane's real `NSScrollView` is
/// read: the last row ends where the laid-out content (the scroll view's document) ends, less the pane's bottom
/// padding, since the Text group is the pane's last group, has no footnote, and its box ends with that row. Modelled
/// on `ExtraLargeTextLayoutTests+Settings`. The Terminal and Shell panes' last rows are whole at Extra Large too (user
/// decision 2026-11-09; step 50 split, DECISIONS 2026-11-14), by the same reading: Terminal ends with its Preview
/// group (the preview box), Shell with its Kite terminal group's "Scroll to bottom on input".
@MainActor
struct SettingsAppearanceFitTests {
    struct Variant: Sendable, CustomTestStringConvertible {
        let size: UITextSize
        let locale: String

        var testDescription: String {
            "\(size.rawValue) · \(locale)"
        }
    }

    nonisolated static let variants: [Variant] = [UITextSize.medium, .extraLarge].flatMap { size in
        ["en", "vi"].map { Variant(size: size, locale: $0) }
    }

    @Test(arguments: variants)
    func lastAppearanceRowIsVisibleWithoutScrolling(_ variant: Variant) async throws {
        let window = Self.settingsWindow(variant, tab: .appearance)
        defer { window.close() }
        try await expectLastRowVisible(in: window, variant: variant)
    }

    @Test(arguments: ["en", "vi"])
    func lastTerminalRowIsWholeAtExtraLarge(_ locale: String) async throws {
        let variant = Variant(size: .extraLarge, locale: locale)
        let window = Self.settingsWindow(variant, tab: .terminal)
        defer { window.close() }
        try await expectLastRowVisible(in: window, variant: variant)
    }

    /// Step 50: the Shell pane (Behaviour, then the Kite terminal group) shows its last row whole at Extra Large.
    @Test(arguments: ["en", "vi"])
    func lastShellRowIsWholeAtExtraLarge(_ locale: String) async throws {
        let variant = Variant(size: .extraLarge, locale: locale)
        let window = Self.settingsWindow(variant, tab: .shell)
        defer { window.close() }
        try await expectLastRowVisible(in: window, variant: variant)
    }

    /// Step 44: the Editor pane (three groups, the last with a footnote) shows all of it, footnote included, without
    /// scrolling, at Medium and Extra Large, in English and Vietnamese.
    @Test(arguments: variants)
    func wholeEditorPaneIsVisibleWithoutScrolling(_ variant: Variant) async throws {
        let window = Self.settingsWindow(variant, tab: .editor)
        defer { window.close() }
        try await expectLastRowVisible(in: window, variant: variant)
    }

    /// Step 49 fix round 1 item 5: the General pane, with the Terminal group (shell integration, remember commands)
    /// and Restore terminal output, fits the Extra Large window or scrolls (the pane's `ScrollView`, as every pane):
    /// shown from its top, never wider than the pane, and its last row comes whole into view at the end of the
    /// scroll.
    @Test(arguments: ["en", "vi"])
    func generalPaneScrollsToItsLastRowAtExtraLarge(_ locale: String) async throws {
        let variant = Variant(size: .extraLarge, locale: locale)
        let window = Self.settingsWindow(variant, tab: .general)
        defer { window.close() }
        let scale = variant.size.scale
        let scrollView = try #require(await Self.paneScrollView(in: window))
        try await Task.sleep(for: SnapshotRenderer.settleTime) // Let the first layout settle before measuring.
        let document = try #require(scrollView.documentView)
        #expect(document.bounds.width <= scrollView.contentView.bounds.width + 0.5, "no horizontal overflow")
        let visible = scrollView.documentVisibleRect
        #expect((document.isFlipped ? visible.minY : document.bounds.height - visible.maxY) == 0, "shown from the top")
        let end = document.isFlipped ? max(0, document.bounds.height - visible.height) : 0
        scrollView.contentView.scroll(to: NSPoint(x: 0, y: end))
        scrollView.reflectScrolledClipView(scrollView.contentView)
        let scrolled = scrollView.documentVisibleRect
        let lastRowBottom = document.bounds.height - scale.length(Layout.settingsBodyVerticalPadding)
        let shownBottom = document.isFlipped ? scrolled.maxY : document.bounds.height - scrolled.minY
        #expect(
            lastRowBottom <= shownBottom + 0.5,
            "\(variant.testDescription): the last row ends at \(lastRowBottom), scrolled to \(shownBottom)"
        )
    }

    private func expectLastRowVisible(in window: NSWindow, variant: Variant) async throws {
        let scale = variant.size.scale
        let scrollView = try #require(await Self.paneScrollView(in: window))
        try await Task.sleep(for: SnapshotRenderer.settleTime) // Let the first layout settle before measuring.
        let document = try #require(scrollView.documentView)
        let visible = scrollView.documentVisibleRect
        let topOffset = document.isFlipped ? visible.minY : document.bounds.height - visible.maxY
        #expect(topOffset == 0, "the pane is shown from its top (not scrolled)")
        let lastRowBottom = document.bounds.height - scale.length(Layout.settingsBodyVerticalPadding)
        #expect(lastRowBottom > 0)
        #expect(
            lastRowBottom <= visible.height,
            "\(variant.testDescription): the last row ends at \(lastRowBottom), the pane shows \(visible.height)"
        )
    }

    /// The real Settings window content on `tab`, at `variant`'s UI text size and language.
    private static func settingsWindow(_ variant: Variant, tab: SettingsTab) -> NSWindow {
        let store = FakeSettingsStore()
        let settings = TextSizeSnapshotTests.theme(variant.size, store: store)
        let view = SettingsView(
            general: GeneralSettingsViewModel(store: store),
            terminal: TerminalSettingsViewModel(appearance: settings, fontLister: FakeMonospacedFontLister()),
            keymap: KeymapSettingsViewModel(store: store),
            navigation: SettingsNavigationViewModel(selectedTab: tab)
        )
        .appTheme(settings)
        .environment(TerminalEngineSettingsViewModel(store: store))
        .environment(TerminalBehaviorSettingsViewModel(store: store)) // As the Settings scene: Shell shows Behaviour.
        .environment(TerminalNotificationSettingsViewModel(
            store: store, poster: FakeLocalNotificationPoster(status: .notDetermined), opener: FakeExternalURLOpener()
        )) // And Notifications (step 50 W4).
        .environment(\.locale, Locale(identifier: variant.locale))
        let scale = variant.size.scale
        let size = NSSize(
            width: scale.length(Layout.settingsWindowWidth),
            height: Layout.contentFrameHeight(windowHeight: Layout.settingsWindowHeight(at: scale))
        )
        return SnapshotRenderer.window(with: view, appearance: .aqua, size: size)
    }

    /// The pane's scroll view once SwiftUI has laid out its content.
    private static func paneScrollView(in window: NSWindow) async -> NSScrollView? {
        var found: NSScrollView?
        _ = await Poll.until {
            window.layoutIfNeeded()
            found = window.contentView.flatMap(scrollView(in:))
            return (found?.documentView?.bounds.height ?? 0) > 0
        }
        return found
    }

    private static func scrollView(in view: NSView) -> NSScrollView? {
        if let scrollView = view as? NSScrollView {
            return scrollView
        }
        return view.subviews.lazy.compactMap(scrollView(in:)).first
    }
}
