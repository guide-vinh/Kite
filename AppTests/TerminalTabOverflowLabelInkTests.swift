import AppKit
import CoreKit
@testable import Kite
import SwiftUI
import Testing

/// Brief 43 Peer 8, in the real strip: the overflow button's drawn label stays inside its slot, at least
/// `Layout.terminalOverflowLabelInset` from each side, so it never reaches a pill. The strip is hosted at every text
/// size, at the minimum window's header (one button after the viewport: "»N" for both sides or the right, "«N") and a
/// wide one (a slot on each side), with a one-digit and a two-digit count, the first, middle and last pill selected.
/// Between the viewport's edge and the next control only the label may differ from the header's background, and only
/// within the slot's label room.
@MainActor
@Suite(.serialized)
struct TerminalTabOverflowLabelInkTests {
    struct Case: CustomTestStringConvertible, Sendable {
        /// The header's width at Medium (scaled with the text size).
        let width: CGFloat
        let count: Int

        var testDescription: String {
            "\(Int(width)) pt, \(count) tabs"
        }
    }

    nonisolated static let cases = [
        Case(width: TerminalTabStripOverflowTests.narrowHeader, count: 7),
        Case(width: TerminalTabStripOverflowTests.narrowHeader, count: 40),
        Case(width: 900, count: 14),
        Case(width: 900, count: 60),
    ]
    /// A channel difference from the background that counts as ink (anti-aliasing fringes below it do not).
    private static let inkThreshold: CGFloat = 0.08

    private func strip(_ test: Case, scale: UIScale) -> TerminalTabStripOverflow {
        TerminalTabStripOverflow(
            available: (test.width * scale.factor).rounded() - 2 * scale.length(Layout.terminalHeaderLeadingInset),
            count: test.count,
            minimumTabWidth: scale.length(Layout.terminalTabMinWidth),
            maximumTabWidth: scale.length(Layout.terminalTabMaxWidth),
            buttonsWidth: scale.length(Layout.terminalHeaderButtonsWidth),
            overflowButtonWidth: scale.length(Layout.terminalHeaderOverflowButtonWidth),
            spacing: scale.length(Layout.terminalPillSpacing)
        )
    }

    @Test(arguments: cases, UITextSize.allCases)
    func theDrawnLabelStaysInsideItsSlot(_ test: Case, size: UITextSize) async throws {
        let scale = size.scale
        let model = strip(test, scale: scale)
        try #require(model.tabsOverflow)
        for selected in [0, test.count / 2, test.count - 1] {
            let bitmap = try await drawing(test, size: size, selected: selected)
            let first = model.firstIndex(revealing: selected, from: 0)
            let buttons = model.overflowButtons(firstIndex: first)
            for (slot, isBefore) in slots(model, scale: scale)
                where (isBefore ? buttons.before : buttons.after) != nil
            {
                try check(bitmap, slot: slot, scale: scale, "\(test) \(size) selected \(selected)")
            }
        }
    }

    /// Each button slot (x from the header's leading edge, points), and whether it is the slot before the viewport.
    private func slots(_ model: TerminalTabStripOverflow, scale: UIScale) -> [(Range<CGFloat>, Bool)] {
        let inset = scale.length(Layout.terminalHeaderLeadingInset)
        let button = scale.length(Layout.iconButtonSize)
        let spacing = scale.length(Layout.terminalPillSpacing)
        let viewportStart = inset + (model.reservesLeadingButton ? button + spacing : 0)
        let trailing = viewportStart + model.viewportWidth + spacing
        var slots = [(trailing ..< trailing + button, false)]
        if model.reservesLeadingButton {
            slots.append((inset ..< inset + button, true))
        }
        return slots
    }

    /// Across the slot and the gaps on both sides of it, ink lies only within the label room, and some ink is there.
    private func check(_ bitmap: NSBitmapImageRep, slot: Range<CGFloat>, scale: UIScale, _ name: String) throws {
        let pixelsPerPoint = CGFloat(bitmap.pixelsWide) / bitmap.size.width
        let spacing = scale.length(Layout.terminalPillSpacing)
        let labelInset = scale.length(Layout.terminalOverflowLabelInset)
        let background = try #require(bitmap.colorAt(x: Int(slot.lowerBound * pixelsPerPoint), y: 0))
        let start = Int(((slot.lowerBound - spacing) * pixelsPerPoint).rounded())
        let end = Int(((slot.upperBound + spacing) * pixelsPerPoint).rounded())
        var inked: [Int] = []
        for x in start ..< end where (0 ..< bitmap.pixelsHigh).contains(where: { y in
            bitmap.colorAt(x: x, y: y).map { isInk($0, against: background) } ?? false
        }) {
            inked.append(x)
        }
        let lowest = try #require(inked.first, "\(name): no label drawn in \(slot)")
        let highest = try #require(inked.last)
        let left = CGFloat(lowest) / pixelsPerPoint - slot.lowerBound
        let right = slot.upperBound - CGFloat(highest + 1) / pixelsPerPoint
        #expect(left >= labelInset, "\(name): label \(left) pt from the slot's left side")
        #expect(right >= labelInset, "\(name): label \(right) pt from the slot's right side")
    }

    private func isInk(_ color: NSColor, against background: NSColor) -> Bool {
        guard let pixel = color.usingColorSpace(.sRGB), let base = background.usingColorSpace(.sRGB) else {
            return false
        }
        let differences = [
            pixel.redComponent - base.redComponent, pixel.greenComponent - base.greenComponent,
            pixel.blueComponent - base.blueComponent,
        ]
        return differences.contains { abs($0) > Self.inkThreshold }
    }

    /// The strip with `selected` chosen, hosted at `size` and settled, drawn into a bitmap.
    private func drawing(_ test: Case, size: UITextSize, selected: Int) async throws -> NSBitmapImageRep {
        let fixture = TerminalTestFixture()
        fixture.sessionProvider.queued = (1 ... test.count).map { FakeTerminalSession(title: "zsh — tab \($0)") }
        await fixture.loader.load()
        let terminal = fixture.makeViewModel()
        await terminal.activate()
        await SnapshotSessions.openTabs(test.count, in: terminal)
        terminal.select(id: terminal.tabs[selected].id)
        let scale = size.scale
        let content = TerminalTabBarView(viewModel: terminal)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .appTheme(TextSizeSnapshotTests.theme(size))
            .environment(\.locale, Locale(identifier: "en"))
        let window = HostingWindowFactory.makeWindow(
            with: content,
            size: NSSize(
                width: (test.width * scale.factor).rounded(),
                height: scale.length(Layout.terminalHeaderHeight)
            )
        )
        defer {
            terminal.terminateAll()
            window.close()
        }
        try await Task.sleep(for: SnapshotRenderer.settleTime)
        let view = try #require(window.contentView)
        let bitmap = try #require(view.bitmapImageRepForCachingDisplay(in: view.bounds))
        view.cacheDisplay(in: view.bounds, to: bitmap)
        return bitmap
    }
}
