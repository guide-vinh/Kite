import AppKit
@testable import Kite
import SwiftUI
import Testing

/// Brief 41 B1: Settings → Keymap's Shortcuts box ends with its content, inside the window. The real `SettingsView` is
/// hosted on the Keymap tab at the Settings window's size (as `SettingsAppearanceFitTests` does) and the pane's real
/// `NSScrollView` is read. The Shortcuts group is the pane's last group and has no footnote, so its box ends where the
/// laid-out content (the scroll view's document) ends, less the pane's bottom padding. With a filter that leaves one
/// row, and with every row, at Medium and Extra Large, in English and Vietnamese, the whole content (that bottom edge
/// and the padding under it) fits the visible pane, so the pane does not scroll; and the box is shorter with one row
/// than with every row (its height follows the rows).
@MainActor
struct KeymapTableFitTests {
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

    /// Where the Shortcuts box ends in the pane's content, the pane's bottom padding under it, and the pane's visible
    /// height.
    private struct PaneHeights {
        let boxBottom: CGFloat
        let padding: CGFloat
        let visible: CGFloat
    }

    @Test(arguments: variants)
    func theBoxEndsInsideTheWindowWithOneRowAndWithEveryRow(_ variant: Variant) async throws {
        let bundle = try LocalizationBundle.bundle(for: variant.locale)
        // Resume AI Session: one row (since G5, "New AI Session" also matches New AI Session in New Worktree).
        let title = bundle.localizedString(
            forKey: "settings.keymap.action.resumeAISession", value: nil, table: "Settings"
        )
        let filtered = try await paneHeights(variant, searchText: title)
        let unfiltered = try await paneHeights(variant, searchText: "")
        for (name, heights) in [("one row", filtered), ("every row", unfiltered)] {
            #expect(
                heights.boxBottom + heights.padding <= heights.visible,
                "\(variant.testDescription), \(name): the box ends at \(heights.boxBottom), the pane shows \(heights.visible)"
            )
        }
        let rowHeight = variant.size.scale.length(Layout.keymapRowHeight)
        #expect(
            unfiltered.boxBottom - filtered.boxBottom >= rowHeight,
            "\(variant.testDescription): one row \(filtered.boxBottom), every row \(unfiltered.boxBottom)"
        )
    }

    private func paneHeights(_ variant: Variant, searchText: String) async throws -> PaneHeights {
        let store = FakeSettingsStore()
        let keymap = KeymapSettingsViewModel(store: store)
        keymap.searchText = searchText
        let bundle = try LocalizationBundle.bundle(for: variant.locale)
        let rowCount = keymap.rows(bundle: bundle, locale: Locale(identifier: variant.locale)).count
        #expect(searchText.isEmpty || rowCount == 1, "the filter leaves one row")
        let window = Self.settingsWindow(variant, store: store, keymap: keymap)
        defer { window.close() }
        let scrollView = try #require(await Self.paneScrollView(in: window))
        try await Task.sleep(for: SnapshotRenderer.settleTime) // Let the first layout (and the table's measure) settle.
        window.layoutIfNeeded()
        let document = try #require(scrollView.documentView)
        let padding = variant.size.scale.length(Layout.settingsBodyVerticalPadding)
        return PaneHeights(
            boxBottom: document.bounds.height - padding,
            padding: padding,
            visible: scrollView.documentVisibleRect.height
        )
    }

    /// The real Settings window content on the Keymap tab, at `variant`'s UI text size and language.
    private static func settingsWindow(
        _ variant: Variant,
        store: FakeSettingsStore,
        keymap: KeymapSettingsViewModel
    ) -> NSWindow {
        let settings = TextSizeSnapshotTests.theme(variant.size, store: store)
        let view = SettingsView(
            general: GeneralSettingsViewModel(store: store),
            terminal: TerminalSettingsViewModel(appearance: settings, fontLister: FakeMonospacedFontLister()),
            keymap: keymap,
            navigation: SettingsNavigationViewModel(selectedTab: .keymap)
        )
        .appTheme(settings)
        .environment(TerminalEngineSettingsViewModel(store: store))
        .environment(\.locale, Locale(identifier: variant.locale))
        let scale = variant.size.scale
        let size = NSSize(
            width: scale.length(Layout.settingsWindowWidth),
            height: Layout.contentFrameHeight(windowHeight: Layout.settingsWindowHeight(at: scale))
        )
        return SnapshotRenderer.window(with: view, appearance: .aqua, size: size)
    }

    /// The pane's scroll view (the outermost one: the table's own scroll view is inside it) once SwiftUI has laid out
    /// its content.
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
