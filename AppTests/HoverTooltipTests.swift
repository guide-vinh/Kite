import CoreGraphics
@testable import Kite
import Testing

/// UX1-15: a row's or tab's tooltip shows only when its text is truncated or the tooltip adds what is not on screen.
struct HoverTooltipTests {
    @Test func textShownInFullGetsNoTooltip() {
        #expect(HoverTooltip.text("main.swift", shown: "main.swift", isTruncated: false) == nil)
        #expect(HoverTooltip.text("Sources/main.swift", addsInformation: false, isTruncated: false) == nil)
    }

    @Test func truncatedTextKeepsItsTooltip() {
        #expect(HoverTooltip.text("main.swift", shown: "main.swift", isTruncated: true) == "main.swift")
        #expect(
            HoverTooltip.text("Sources/main.swift", addsInformation: false, isTruncated: true) == "Sources/main.swift"
        )
    }

    @Test func aTooltipThatSaysMoreStays() {
        // An editor tab's project-relative path, a pill's full session title.
        let path = "Sources/main.swift"
        #expect(HoverTooltip.text(path, shown: "main.swift", isTruncated: false) == path)
        #expect(HoverTooltip.text("zsh — claude", shown: "claude", isTruncated: false) == "zsh — claude")
    }

    @Test func anEmptyTooltipIsNone() {
        #expect(HoverTooltip.text("", shown: "x", isTruncated: true) == nil)
    }

    @Test(arguments: [
        (nil, nil, false),
        (100.0, nil, false),
        (nil, 50.0, false),
        (100.0, 100.0, false),
        (100.4, 100.0, false), // Layout rounding.
        (101.0, 100.0, true),
        (100.0, 0.0, true), // A part that gave way altogether.
    ] as [(Double?, Double?, Bool)])
    func truncation(ideal: Double?, shown: Double?, expected: Bool) {
        let truncated = HoverTooltip.isTruncated(ideal: ideal.map { CGFloat($0) }, shown: shown.map { CGFloat($0) })
        #expect(truncated == expected)
    }
}
