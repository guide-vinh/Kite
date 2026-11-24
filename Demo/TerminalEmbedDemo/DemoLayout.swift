import Foundation

/// The demo's sizes (CLAUDE.md §4: no inline magic numbers).
enum DemoLayout {
    /// The terminal font size the demo starts with, in points.
    static let defaultFontSize = 13.0
    /// How much one press of Smaller or Larger Text changes the font size, in points.
    static let fontSizeStep = 2.0
    /// The smallest and largest font size the buttons reach, in points.
    static let fontSizeRange = 9.0 ... 28.0
    /// The window's first and smallest size, in points.
    static let windowWidth = 720.0
    static let windowHeight = 440.0
    /// The padding around the font buttons, in points.
    static let toolbarPadding = 8.0
}
