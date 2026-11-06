import AppKit
@testable import Kite
import SwiftUI
import Testing

/// The Get Info grid uses the width the block offers it: `min(main width − padding, Layout.fileInfoMaxWidth)` in a
/// wide main area (so a long name has the full title column), and no more than the offer in a narrow one.
@MainActor
struct FileInfoBlockLayoutTests {
    /// The user's long name from the defect report (wrapped and truncated beside free space).
    private static let name = "ProjectCommandsCloseCommandRouterIntegrationTests.swift"
    private static let path = "~/Developer/Kite/" + name
    private static let wideMainWidth: CGFloat = 900
    private static let narrowMainWidth: CGFloat = 400
    /// Minimum grid width expected at the wide main width: the Kite Sky group maximum (spec round 4, "card max width
    /// 560"; the earlier acceptance value was 600 for the 640 pt block).
    private static let wideMinimumWidth: CGFloat = 560
    /// Allowed difference from the offered width (pixel rounding).
    private static let tolerance: CGFloat = 1

    private func gridWidth(mainWidth: CGFloat) -> CGFloat {
        let grid = FileInfoGridView(
            icon: .icon(FileIconSource.fileType(ofName: Self.name)),
            icons: FileIconStore(provider: FakeFileIconProvider()),
            name: Self.name,
            path: Self.path,
            details: [
                (Text(verbatim: "Kind"), Text(verbatim: "Swift Source")),
                (Text(verbatim: "Size"), Text(verbatim: "18 kB")),
            ]
        )
        let offered = min(
            mainWidth - 2 * Layout.spacingXLarge.base,
            Layout.fileInfoMaxWidth.base
        ) // As `FileInfoBlockView`.
        let controller = NSHostingController(rootView: grid)
        return controller.sizeThatFits(in: NSSize(width: offered, height: .greatestFiniteMagnitude)).width
    }

    @Test func wideMainAreaGivesTheGridItsMaximumWidth() {
        let width = gridWidth(mainWidth: Self.wideMainWidth)
        #expect(width >= Self.wideMinimumWidth)
        #expect(abs(width - Layout.fileInfoMaxWidth.base) <= Self.tolerance)
    }

    @Test func narrowMainAreaShrinksTheGridWithinThePadding() {
        let width = gridWidth(mainWidth: Self.narrowMainWidth)
        let available = Self.narrowMainWidth - 2 * Layout.spacingXLarge.base
        #expect(width <= available + Self.tolerance)
        #expect(abs(width - available) <= Self.tolerance) // Still uses all of it.
    }
}
