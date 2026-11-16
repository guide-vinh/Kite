import AppKit
@testable import Kite
import Testing

/// Brief 43 Peer 8: the overflow button's label fits its slot. `p-tabs-overflow-extraLarge-en-dark` row 2 showed one
/// button's "‹2›3" wider than the slot, touching the selected pill. Now the label is one chevron and one number ("«N"
/// or "»N"), and it keeps `Layout.terminalOverflowLabelInset` (the strip's pill gap) clear on each side of the slot.
/// Measured with the label's real fonts (`Typography.terminalOverflowChevron` / `.terminalOverflowCount` resolved at
/// each text size): every count from 1 to `maximumCount`, EN and VI number formatting, both chevrons, at the count's
/// smallest scale; one-digit counts at full size. The slot is placed by the strip model beside the viewport, with the
/// gap between it and every pill.
struct TerminalTabOverflowLabelFitTests {
    /// The largest count checked: two digits. A strip hides 100 or more tabs only with over 100 tabs open (not
    /// covered; see the brief 43 Peer 8 report).
    static let maximumCount = 99
    static let languages = ["en", "vi"]

    /// The chevron's width at `scale` (the SF Symbol at the resolved glyph size, semibold, as `Image` draws it).
    private func chevronWidth(_ symbol: String, at scale: UIScale) throws -> CGFloat {
        let configuration = NSImage.SymbolConfiguration(
            pointSize: scale.resolvedSize(Typography.terminalOverflowChevron), weight: .semibold
        )
        let image = try #require(
            NSImage(systemSymbolName: symbol, accessibilityDescription: nil)?.withSymbolConfiguration(configuration)
        )
        return image.size.width
    }

    /// The count's width at `scale`, its font shrunk by `factor` (as `minimumScaleFactor` shrinks it).
    private func countWidth(_ count: Int, language: String, at scale: UIScale, factor: CGFloat) -> CGFloat {
        let text = count.formatted(.number.locale(Locale(identifier: language)))
        let size = scale.resolvedSize(Typography.terminalOverflowCount) * factor
        let font = NSFont.systemFont(ofSize: size, weight: .semibold)
        return (text as NSString).size(withAttributes: [.font: font]).width
    }

    @Test(arguments: UITextSize.allCases)
    func theLabelRoomIsTheSlotMinusTheGapOnEachSide(size: UITextSize) {
        let scale = size.scale
        let room = Layout.terminalOverflowLabelWidth(at: scale)
        let inset = scale.length(Layout.terminalOverflowLabelInset)
        #expect(inset >= scale.length(Layout.terminalPillSpacing), "at least the strip's pill gap")
        #expect(inset > 0)
        #expect(room + 2 * inset == scale.length(Layout.iconButtonSize))
    }

    /// Every count up to two digits, both chevrons, EN and VI: chevron plus count at its smallest scale fits the room.
    @Test(arguments: UITextSize.allCases, languages)
    func everyLabelFitsItsRoom(size: UITextSize, language: String) throws {
        let scale = size.scale
        let room = Layout.terminalOverflowLabelWidth(at: scale)
        let minimum = Layout.terminalOverflowCountMinimumScale
        for symbol in [SymbolName.terminalOverflow, SymbolName.terminalOverflowLeading] {
            let chevron = try chevronWidth(symbol, at: scale)
            var widest: CGFloat = 0
            for count in 1 ... Self.maximumCount {
                widest = max(widest, chevron + countWidth(count, language: language, at: scale, factor: minimum))
            }
            #expect(widest <= room, "\(size) \(language) \(symbol): \(widest) > \(room)")
        }
    }

    /// One-digit counts (the common case) need no shrinking.
    @Test(arguments: UITextSize.allCases, languages)
    func oneDigitCountsFitAtFullSize(size: UITextSize, language: String) throws {
        let scale = size.scale
        let room = Layout.terminalOverflowLabelWidth(at: scale)
        for symbol in [SymbolName.terminalOverflow, SymbolName.terminalOverflowLeading] {
            let chevron = try chevronWidth(symbol, at: scale)
            for count in 1 ... 9 {
                let width = chevron + countWidth(count, language: language, at: scale, factor: 1)
                #expect(width <= room, "\(size) \(language) \(symbol) \(count): \(width) > \(room)")
            }
        }
    }

    /// The strip model places each button's slot beside the viewport: its frame overlaps no pill's, and its label
    /// room keeps at least the pill gap from every pill (every case of `TerminalTabStripOverflowTests`, every rest).
    @Test(arguments: TerminalTabStripOverflowTests.cases, [7, 14, 40])
    func theSlotOverlapsNoPill(_ test: TerminalTabStripOverflowTests.Case, count: Int) {
        let strip = test.strip(count: count)
        guard strip.tabsOverflow else {
            return
        }
        let scale = test.scale
        let button = scale.length(Layout.iconButtonSize)
        let inset = scale.length(Layout.terminalOverflowLabelInset)
        let viewportStart = strip.reservesLeadingButton ? button + test.spacing : 0
        let viewportEnd = viewportStart + strip.viewportWidth
        var slots = [viewportEnd + test.spacing ..< viewportEnd + test.spacing + button]
        if strip.reservesLeadingButton {
            slots.append(0 ..< button)
        }
        for first in 0 ... strip.maximumFirstIndex {
            let pills = strip.visibleRange(firstIndex: first).map { index in
                let start = viewportStart + strip.pillStart(index) - strip.pillStart(first)
                return start ..< start + strip.pillWidth(index)
            }
            for slot in slots {
                let label = slot.lowerBound + inset ..< slot.upperBound - inset
                for pill in pills {
                    #expect(!slot.overlaps(pill), "\(test.name) \(count) @\(first): \(slot) vs \(pill)")
                    let gap = max(label.lowerBound - pill.upperBound, pill.lowerBound - label.upperBound)
                    #expect(gap >= test.spacing, "\(test.name) \(count) @\(first): gap \(gap)")
                }
            }
        }
    }
}
