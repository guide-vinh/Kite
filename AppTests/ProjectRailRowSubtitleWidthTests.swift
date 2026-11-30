import AppKit
@testable import Kite
import SwiftUI
import Testing

/// RAILPOLISH: an expanded rail row's status glyphs sit on the title line only, so its second line (branch, path,
/// changes) takes the same width with four glyphs as with none, and no glyph overlaps a text, at every UI text size.
/// Measured on the real row hosted in a window: the frames of its texts as SwiftUI lays them out (accessibility).
@MainActor
struct ProjectRailRowSubtitleWidthTests {
    /// A branch far longer than any row, so the second line truncates and fills the width it is given.
    private static let longBranch = "feature/project-icon-plate-hairline-and-the-current-row-branch"

    /// A name long enough to truncate before the glyphs.
    private static let longName = "maple-web-storefront-and-checkout-service"

    /// A row with all four status glyphs (dirty, terminal, Claude, bell) or none.
    private static func item(glyphs: Bool) -> ProjectRailItem {
        ProjectRailItem(
            url: URL(filePath: "/Developer/\(longName)", directoryHint: .isDirectory),
            snapshot: ProjectRailSnapshot(branch: longBranch, changedFileCount: glyphs ? 3 : 0, hasBellMark: glyphs),
            terminal: ProjectTerminalStatus(isTerminalRunning: glyphs, claude: glyphs ? .running : .none)
        )
    }

    /// The frames (window coordinates) of the row's texts, by their full text.
    private static func textFrames(of item: ProjectRailItem, scale: UIScale) -> [String: CGRect] {
        let row = ProjectRailRowContent(
            item: item,
            isCurrent: true,
            isHovered: false,
            isPressed: false,
            isFocused: false
        )
        .environment(\.uiScale, scale)
        .environment(\.locale, Locale(identifier: "en"))
        .environment(\.palette, Palette(theme: .kiteSky))
        let host = NSHostingView(rootView: row)
        let size = host.fittingSize
        let window = NSWindow(
            contentRect: NSRect(origin: .zero, size: size), styleMask: [.borderless], backing: .buffered, defer: false
        )
        window.isReleasedWhenClosed = false
        window.contentView = host
        host.layoutSubtreeIfNeeded()
        let elements = LayoutElementCollector.collect(in: window).elements
        window.close()
        return Dictionary(elements.filter { !$0.label.isEmpty }.map { ($0.label, $0.frame) }) { first, _ in first }
    }

    @Test(arguments: UITextSize.allCases) func secondLineIgnoresTheGlyphs(_ size: UITextSize) throws {
        let scale = size.scale
        let plain = Self.textFrames(of: Self.item(glyphs: false), scale: scale)
        let busyItem = Self.item(glyphs: true)
        #expect(ProjectRailGlyph.glyphs(for: busyItem).count == 4)
        let busy = Self.textFrames(of: busyItem, scale: scale)
        let detailKey = try #require(plain.keys.first { $0.hasPrefix(Self.longBranch) })
        let plainDetail = try #require(plain[detailKey])
        let busyDetail = try #require(busy.first { $0.key.hasPrefix(Self.longBranch) }?.value)
        #expect(plainDetail.width > 0)
        // Both truncate; the ellipsis may land one character apart.
        let character = scale.length(ScalableLength(Layout.projectRailRowDetailSize))
        #expect(abs(busyDetail.width - plainDetail.width) <= character, "\(busyDetail.width) vs \(plainDetail.width)")
        #expect(abs(busyDetail.minX - plainDetail.minX) < 1)
        // Nothing runs past the plate's trailing padding, and the name stops before the glyphs.
        let rowWidth = scale.length(Layout.projectRailExpandedWidth)
        let plateEnd = (rowWidth + scale.length(Layout.projectRailRowPlateWidth)) / 2
        let textEnd = plateEnd - scale.length(Layout.projectRailRowTrailingPadding)
        #expect(busyDetail.maxX <= textEnd + 1)
        let name = try #require(busy[Self.longName])
        let glyphs = NSHostingView(rootView: ProjectRailRowGlyphs(item: busyItem)
            .environment(\.uiScale, scale)
            .environment(\.palette, Palette(theme: .kiteSky))
            .fixedSize()).fittingSize.width
        let glyphsStart = textEnd - glyphs
        let nameEnd = name.maxX + scale.length(Layout.projectRailRowGlyphsGap)
        #expect(nameEnd <= glyphsStart + 1, "\(nameEnd) vs \(glyphsStart)")
    }
}
