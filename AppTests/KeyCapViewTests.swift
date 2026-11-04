import AppKit
@testable import Kite
import SwiftUI
import Testing

/// Key caps are never narrower than tall (brief 28b): a one-glyph cap is square-ish, a wider one keeps its width.
@MainActor
struct KeyCapViewTests {
    private func fittingSize(_ text: String) -> NSSize {
        NSHostingView(rootView: KeyCapView(text: text)).fittingSize
    }

    @Test(arguments: ["⌘", "⌥", "O", "1"])
    func oneGlyphCapIsAtLeastAsWideAsTall(text: String) {
        let size = fittingSize(text)
        #expect(size.height > 0)
        #expect(size.width >= size.height, "\(text): \(size)")
    }

    @Test func multiGlyphCapIsWiderThanTall() {
        let size = fittingSize("⌘O")
        #expect(size.width > size.height, "\(size)")
        #expect(fittingSize("⌘O").height == fittingSize("O").height)
    }
}
