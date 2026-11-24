import CoreGraphics

/// The sizes of the package's default terminal chrome (`TerminalSurfaceDefaultChrome`), in points.
enum TerminalUILayout {
    /// The space around the terminal view.
    static let terminalVerticalPadding: CGFloat = 12
    static let terminalHorizontalPadding: CGFloat = 16
    /// The space between the items of the exit bar and of the error placeholder.
    static let spacing: CGFloat = 8
    /// The exit bar's side padding and smallest height.
    static let barHorizontalPadding: CGFloat = 12
    static let barMinHeight: CGFloat = 32
    /// The error placeholder's padding and the widest its message is set.
    static let placeholderPadding: CGFloat = 24
    static let placeholderMessageMaxWidth: CGFloat = 420
}
