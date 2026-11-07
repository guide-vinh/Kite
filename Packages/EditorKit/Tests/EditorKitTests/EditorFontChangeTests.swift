import AppKit
@testable import EditorKit
import Testing

/// A font size change on an open editor (View > Bigger / Smaller): the line at the top of the viewport stays there,
/// and the gutter and line height follow the new font.
@MainActor
struct EditorFontChangeTests {
    /// Long enough that AppKit's own scroll anchoring (non-contiguous layout) does not keep the line by itself.
    private static let lineCount = 5000
    private static let text = (1 ... lineCount).map { "line \($0)" }.joined(separator: "\n")
    /// The 0-based line scrolled to the top before the change.
    private static let topLine = 3000

    private static func configuration(fontSize: Double) -> EditorConfiguration {
        var configuration = TestPalette.configuration()
        configuration.fontSize = fontSize
        return configuration
    }

    private func lineHeight(_ harness: EditorHarness) throws -> CGFloat {
        let layoutManager = try #require(harness.layoutManager)
        layoutManager.ensureLayout(forCharacterRange: NSRange(location: 0, length: 1))
        return layoutManager.lineFragmentRect(forGlyphAt: 0, effectiveRange: nil).height
    }

    @Test(arguments: [(13.0, 26.0), (13.0, 8.0), (20.0, 36.0), (36.0, 35.0)])
    func fontChangeKeepsTheTopVisibleLine(from oldSize: Double, to newSize: Double) {
        let harness = EditorHarness(text: Self.text, configuration: Self.configuration(fontSize: oldSize))
        defer { harness.close() }
        harness.highlight()
        harness.controller.scrollToTop(ofLine: Self.topLine)
        #expect(harness.controller.topVisibleLine() == Self.topLine)
        let originBefore = harness.controller.scrollView.contentView.bounds.origin.y

        harness.controller.update(buffer: harness.buffer, configuration: Self.configuration(fontSize: newSize))
        harness.highlight()

        #expect(harness.controller.topVisibleLine() == Self.topLine)
        #expect(harness.controller.scrollView.contentView.bounds.origin.y != originBefore, "the offset was rescaled")
    }

    /// At the top of the text the viewport's edge sits above the first line, in the text container's inset: a font
    /// size change keeps it there. Before the fix the anchor clamped that negative offset to 0 and scrolled the inset
    /// out of view, so the text moved up by the inset (brief 30 fix round 4, cause F).
    @Test(arguments: [(13.0, 8.0), (13.0, 36.0), (8.0, 36.0)])
    func fontChangeAtTheTopKeepsTheInset(from oldSize: Double, to newSize: Double) {
        let harness = EditorHarness(text: Self.text, configuration: Self.configuration(fontSize: oldSize))
        defer { harness.close() }
        harness.highlight()
        let originBefore = harness.controller.scrollView.contentView.bounds.origin.y

        harness.controller.update(buffer: harness.buffer, configuration: Self.configuration(fontSize: newSize))
        harness.highlight()

        #expect(harness.controller.scrollView.contentView.bounds.origin.y == originBefore)
        #expect(harness.controller.topVisibleLine() == 0)
    }

    @Test func gutterWidthAndLineHeightGrowWithTheFont() throws {
        let harness = EditorHarness(text: Self.text, configuration: Self.configuration(fontSize: 12))
        defer { harness.close() }
        harness.highlight()
        let gutterBefore = harness.controller.gutter.ruleThickness
        let lineBefore = try lineHeight(harness)

        harness.controller.update(buffer: harness.buffer, configuration: Self.configuration(fontSize: 24))
        harness.highlight()

        #expect(harness.controller.gutter.ruleThickness > gutterBefore)
        #expect(try lineHeight(harness) > lineBefore)
        #expect(harness.controller.gutter.font.pointSize == CGFloat(24) * EditorLayout.gutterFontScale)
    }

    /// A layout change other than the font (here the tab width, on text without tabs) leaves the scroll position
    /// exactly where it was: it takes the anchor path (`changesLayout`), and without the restore AppKit's relayout
    /// moves the origin (checked by disabling the restore). Non-layout changes: `EditorScrollAnchorScopeTests`.
    @Test func otherConfigurationChangesDoNotScroll() {
        let harness = EditorHarness(text: Self.text)
        defer { harness.close() }
        harness.highlight()
        harness.controller.scrollToTop(ofLine: Self.topLine)
        let origin = harness.controller.scrollView.contentView.bounds.origin

        var configuration = harness.controller.configuration
        configuration.tabWidth = 2
        harness.controller.update(buffer: harness.buffer, configuration: configuration)

        #expect(harness.controller.scrollView.contentView.bounds.origin == origin)
    }
}
