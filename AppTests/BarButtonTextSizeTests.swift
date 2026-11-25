import AppKit
@testable import Kite
import SwiftUI
import Testing

/// G4 review: the terminal bars' buttons (the exit bar's Restart, the Resume offer's Resume) share `BarButtonStyle`,
/// whose title is the bar's text style, so it grows with the UI text size like the message beside it, and the button
/// stays inside the bar's minimum height at every size.
@MainActor
struct BarButtonTextSizeTests {
    private func size(_ title: String, at textSize: UITextSize) -> NSSize {
        let button = Button {} label: {
            Text(verbatim: title)
        }
        .buttonStyle(BarButtonStyle())
        .environment(\.uiScale, textSize.scale)
        .environment(\.palette, Palette(theme: .kiteSky))
        return NSHostingView(rootView: button).fittingSize
    }

    @Test(arguments: ["Restart", "Resume", "Khởi động lại", "Tiếp tục"])
    func theTitleGrowsWithTheTextSize(title: String) {
        let sizes = UITextSize.allCases.map { size(title, at: $0) }
        for (smaller, larger) in zip(sizes, sizes.dropFirst()) {
            #expect(larger.width > smaller.width, "\(title): \(sizes)")
            #expect(larger.height >= smaller.height, "\(title): \(sizes)")
        }
    }

    @Test(arguments: UITextSize.allCases)
    func theButtonFitsInTheBar(textSize: UITextSize) {
        let button = size("Khởi động lại", at: textSize)
        #expect(button.height <= textSize.scale.length(Layout.barMinHeight), "\(textSize): \(button)")
    }
}
