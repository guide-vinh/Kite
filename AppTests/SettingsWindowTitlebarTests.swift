import AppKit
@testable import Kite
import Testing

/// PO report on 0.1.1 (build 4, macOS 27.0.1): in the real Settings window the tab glyphs sat under the title bar, at
/// the traffic lights' height and barely visible, the labels right under its edge, and the selected chip showed only
/// around the label. The tab bar ran under the transparent title bar (the content ignored the top safe area), where
/// the window's title bar container draws over the content; snapshot renders capture the content view only, so they
/// never showed it. This opens the Settings scene's own window in the test host (the window SwiftUI builds for
/// `KiteApp`'s `Settings` scene, with its real style mask and title bar) and checks that every tab chip, glyph, label
/// and chip plate, lies below the title bar and clear of the traffic lights.
@MainActor
struct SettingsWindowTitlebarTests {
    /// The menu item's key equivalent that opens the Settings scene (SwiftUI's Settings… item, ⌘,).
    private static let settingsKeyEquivalent = ","
    /// The window SwiftUI creates for the `Settings` scene.
    private static let settingsWindowIdentifier = "com_apple_SwiftUI_Settings_window"
    /// Points a chip's frame may differ from the chip's size (rounding of SwiftUI's accessibility frames).
    private static let sizeTolerance: CGFloat = 1

    @Test func tabChipsSitBelowTheTitleBar() async throws {
        let window = try await Self.openSettingsWindow()
        defer { window.close() }
        try #require(window.styleMask.contains(.titled), "a real titled window")
        let titlebarHeight = window.frame.height - window.contentLayoutRect.height
        #expect(titlebarHeight > 0, "the window has a title bar")
        #expect(titlebarHeight == Layout.titlebarHeightWithoutToolbar)
        #expect(window.frame.height == Layout.settingsWindowHeight(at: UITextSize.medium.scale), "content + title bar")
        let buttons = Self.trafficLightFrames(in: window)
        #expect(buttons.count == 3, "the window shows its traffic lights")
        let chips = try Self.tabChipFrames(in: window)
        let chipHeight = Layout.settingsTabHeight.base // The test host runs at the default text size, Medium.
        for (tab, frame) in chips {
            #expect(frame.minY >= titlebarHeight, "\(tab) chip \(frame) starts under the \(titlebarHeight) pt bar")
            #expect(abs(frame.height - chipHeight) <= Self.sizeTolerance, "\(tab) chip is whole: \(frame)")
            for button in buttons {
                #expect(!frame.intersects(button), "\(tab) chip \(frame) overlaps a traffic light \(button)")
            }
        }
    }

    /// Render evidence: the real window, title bar and traffic lights included, as
    /// `settings-real-window-<light|dark>.png`.
    @Test(.enabled(if: SnapshotRenderer.isRendering))
    func realWindowRender() async throws {
        let directory = try #require(try SnapshotRenderer.outputDirectory())
        let window = try await Self.openSettingsWindow()
        defer { window.close() }
        for (name, appearance) in [("light", NSAppearance.Name.aqua), ("dark", .darkAqua)] {
            window.appearance = NSAppearance(named: appearance)
            let bitmap = try #require(try await SnapshotRenderer.capture(window))
            try SnapshotRenderer.write(bitmap, to: directory.appending(path: "settings-real-window-\(name).png"))
        }
    }

    /// Opens the Settings window through its menu item, as ⌘, does, and waits for it.
    private static func openSettingsWindow() async throws -> NSWindow {
        let appMenu = try #require(NSApp.mainMenu?.items.first?.submenu, "the app menu")
        let index = try #require(
            appMenu.items.firstIndex {
                $0.keyEquivalent == settingsKeyEquivalent && $0.keyEquivalentModifierMask == .command
            },
            "the Settings… item"
        )
        appMenu.performActionForItem(at: index)
        var found: NSWindow?
        #expect(await Poll.until {
            found = NSApp.windows.first { $0.identifier?.rawValue == settingsWindowIdentifier && $0.isVisible }
            return found != nil
        }, "the Settings window opened")
        let window = try #require(found)
        try await Task.sleep(for: SnapshotRenderer.settleTime)
        return window
    }

    /// The close, minimize and zoom buttons' frames, in window coordinates from the top-left corner (as
    /// `LayoutElement` frames are).
    private static func trafficLightFrames(in window: NSWindow) -> [CGRect] {
        [NSWindow.ButtonType.closeButton, .miniaturizeButton, .zoomButton].compactMap { kind in
            guard let button = window.standardWindowButton(kind), !button.isHidden else {
                return nil // Not shown: nothing to overlap.
            }
            let rect = button.convert(button.bounds, to: nil)
            return CGRect(x: rect.minX, y: window.frame.height - rect.maxY, width: rect.width, height: rect.height)
        }
    }

    /// Each tab chip's accessibility frame (the chip: glyph, label and plate), found by its localized label.
    private static func tabChipFrames(in window: NSWindow) throws -> [(SettingsTab, CGRect)] {
        let elements = LayoutElementCollector.collect(in: window).elements
        var frames: [(SettingsTab, CGRect)] = []
        for tab in SettingsTab.allCases {
            let key = "settings.tab.\(tab.rawValue)"
            let label = Bundle.main.localizedString(forKey: key, value: nil, table: "Settings")
            let chip = try #require(
                elements.first { $0.source == .swiftUI && $0.label == label && !$0.frame.isEmpty },
                "the \(tab) chip (\(label))"
            )
            frames.append((tab, chip.frame))
        }
        return frames
    }
}
