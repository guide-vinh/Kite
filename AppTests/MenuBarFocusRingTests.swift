import AppKit
@testable import Kite
import SwiftUI
import Testing

/// The menu bar panel's keyboard focus: the focused item shows a whole ring inside the panel, light and dark. The rows
/// are focused with real ↓ and ↑ in the panel. Buttons take the focus only with macOS keyboard navigation, a setting a
/// test must not depend on (CLAUDE.md §8): here the footer's item is drawn focused, and the live check
/// `steps/usage/h4-focus-ring.steps` walks the real panel with Tab.
@MainActor
struct MenuBarFocusRingTests {
    nonisolated static let appearances: [NSAppearance.Name] = [.aqua, .darkAqua]
    /// The largest channel difference between a ring pixel and the accent (`SettingsControlKeyboardTests`: 0.08).
    private static let accentDistance = 0.12
    /// The share of a side's straight part that must be accent.
    private static let wholeShare = 0.98
    /// From the last row up past the rows first in view, so the list scrolls back.
    private static let stepsUp = 6

    @Test(.tags(.rendering), .runsRendering, arguments: appearances)
    func everyRowsRingIsWhole(appearance: NSAppearance.Name) async throws {
        let fixture = MenuBarPanelFixture(state: .many)
        let view = MenuBarSessionsView(viewModel: fixture.viewModel, actions: .none, appName: "Kite")
        let window = host(view, appearance: appearance)
        defer { window.close() }
        let count = fixture.viewModel.snapshot.rows.count
        #expect(CGFloat(count) > Layout.menuBarListVisibleRows, "the list scrolls, so its edges fade")
        let height = Layout.menuBarRowHeight.base
        for step in 1 ... count {
            try await press(.downArrow, in: window)
            try expectWholeRing(in: window, height: height, "down \(step)", appearance)
        }
        for step in 1 ... Self.stepsUp {
            try await press(.upArrow, in: window)
            try expectWholeRing(in: window, height: height, "up \(step)", appearance)
        }
    }

    @Test(.tags(.rendering), .runsRendering, arguments: appearances)
    func aFooterItemsRingIsWhole(appearance: NSAppearance.Name) async throws {
        let height = Layout.menuBarFooterItemHeight.base
        let item = Button {} label: {
            Color.clear.frame(height: height)
        }
        .buttonStyle(MenuBarItemButtonStyle(isFocused: true))
        .frame(width: Layout.menuBarPanelWidth.base)
        .clipped() // As the panel's edge.
        .padding(.vertical, Layout.menuBarSectionInset.base)
        .background(Palette(theme: .kiteSky).contentBackground)
        let window = host(item, appearance: appearance)
        defer { window.close() }
        try await Task.sleep(for: SnapshotRenderer.settleTime)
        try expectWholeRing(in: window, height: height, "footer item", appearance)
        let disabled = host(item.disabled(true), appearance: appearance)
        defer { disabled.close() }
        try await Task.sleep(for: SnapshotRenderer.settleTime)
        #expect(try Bitmap(disabled, accent: accent(appearance)).side(atX: Self.sideX).isEmpty)
    }

    // MARK: Private

    /// The middle of the ring's left side, from the panel's edge.
    private static let sideX = Layout.popupRowInset.base + Layout.menuBarFocusRingWidth / 2

    private func host(_ view: some View, appearance: NSAppearance.Name) -> NSWindow {
        let content = view.appTheme(TextSizeSnapshotTests.theme(.medium))
        let window = SnapshotRenderer.window(
            with: content, appearance: appearance, size: NSHostingView(rootView: content).fittingSize
        )
        window.colorSpace = .sRGB // Not the display's profile (`SettingsControlKeyboardTests.host`).
        window.makeKeyAndOrderFront(nil)
        return window
    }

    private func press(_ key: KeyEquivalent, in window: NSWindow) async throws {
        try await Task.sleep(for: SnapshotRenderer.settleTime)
        try window.sendEvent(RealKeyEvent.keyDown(for: Shortcut(key: key.character, modifiers: [])))
        try await Task.sleep(for: SnapshotRenderer.settleTime)
    }

    private func accent(_ appearance: NSAppearance.Name) throws -> RGBA {
        try UIContrastBackdrops.asset(.accentColor, ContrastScope(theme: .kiteSky, appearance: appearance))
    }

    /// One ring: its left and right sides are equal and as long as the item's straight part, its top and bottom are
    /// drawn from corner to corner, and it is as high as the item.
    private func expectWholeRing(
        in window: NSWindow, height: CGFloat, _ name: String, _ appearance: NSAppearance.Name
    ) throws {
        let bitmap = try Bitmap(window, accent: accent(appearance))
        let width = CGFloat(bitmap.columns) / bitmap.scale
        let left = bitmap.side(atX: Self.sideX)
        let right = bitmap.side(atX: width - Self.sideX)
        let straight = Int((height - 2 * Layout.Radius.group) * bitmap.scale * Self.wholeShare)
        #expect(left.count >= straight, "\(name): left side \(left.count) of \(straight) px")
        #expect(right.count >= straight, "\(name): right side \(right.count) of \(straight) px")
        let inset = Layout.popupRowInset.base + 2 * Layout.Radius.group
        let edges = bitmap.fullRows(fromX: inset, toX: width - inset, share: Self.wholeShare)
        let top = try #require(edges.first, "\(name): no top or bottom side")
        let bottom = try #require(edges.last)
        #expect(abs(CGFloat(bottom - top + 1) - height * bitmap.scale) <= 2, "\(name): top \(top), bottom \(bottom)")
    }

    /// Which pixels of a window's content are accent coloured.
    private struct Bitmap {
        let columns: Int
        let scale: CGFloat
        private let isAccent: [Bool]

        @MainActor
        init(_ window: NSWindow, accent: RGBA) throws {
            let view = try #require(window.contentView)
            let pixels = PixelProbe.pixels(in: window)
            let probe = try #require(view.bitmapImageRepForCachingDisplay(in: view.bounds))
            columns = probe.pixelsWide
            scale = CGFloat(probe.pixelsWide) / view.bounds.width
            isAccent = pixels.map {
                max(abs($0.red - accent.red), abs($0.green - accent.green), abs($0.blue - accent.blue))
                    <= MenuBarFocusRingTests.accentDistance
            }
        }

        /// The accent rows in the column at `x` points.
        func side(atX x: CGFloat) -> [Int] {
            let column = Int(x * scale)
            return (0 ..< isAccent.count / columns).filter { isAccent[$0 * columns + column] }
        }

        /// The rows that are accent over `share` of the width between the two points.
        func fullRows(fromX: CGFloat, toX: CGFloat, share: Double) -> [Int] {
            let range = Int(fromX * scale) ..< Int(toX * scale)
            return (0 ..< isAccent.count / columns).filter { row in
                let accent = range.count { isAccent[row * columns + $0] }
                return Double(accent) >= share * Double(range.count)
            }
        }
    }
}
