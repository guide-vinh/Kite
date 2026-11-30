import CoreGraphics
import Foundation

/// Whether a project window shows its terminal maximized, from Accessibility readings (pure, tested).
///
/// Before, a maximized terminal hid the rail, so the harness required the rail gone. Today the window keeps the rail
/// while the terminal is maximized, drawn collapsed so its tiles still switch projects and show their bells
/// (`ProjectRailSidebar.forcesCollapsed`). While it forces the rail collapsed, the rail's footer leaves out its
/// Expand / Collapse Rail button (`ProjectRailFooterView`, "expanding would do nothing in this window"), which is
/// the Accessibility sign of that state. So maximized means: the rail is either gone (a window without a rail) or
/// shown without its Expand / Collapse Rail button, and the terminal covers most of the window's area to the right
/// of the rail (HARNESS2 run 1: 976 × 651 in a 1100 × 728 window beside the collapsed rail is 0.79 of the whole
/// window, so the whole window is no longer the measure).
public struct MaximizedLayout: Sendable, Equatable {
    /// The Kite terminal's text area, `nil` when not found.
    public let terminal: CGRect?
    public let window: CGRect?
    public let railShown: Bool
    /// The rail's frame, when it has one.
    public let railFrame: CGRect?
    /// The rail footer's "Expand Rail" or "Collapse Rail" button is in the window.
    public let railToggleShown: Bool

    public init(
        terminal: CGRect?,
        window: CGRect?,
        railShown: Bool,
        railToggleShown: Bool,
        railFrame: CGRect? = nil
    ) {
        self.terminal = terminal
        self.window = window
        self.railShown = railShown
        self.railToggleShown = railToggleShown
        self.railFrame = railFrame
    }

    /// The window's area right of the rail (the whole window without a rail frame).
    public var contentArea: CGRect? {
        guard let window else { return nil }
        guard let railFrame, railFrame.maxX > window.minX, railFrame.maxX < window.maxX else { return window }
        return CGRect(x: railFrame.maxX, y: window.minY, width: window.maxX - railFrame.maxX, height: window.height)
    }

    /// The rail is gone or forced collapsed (no Expand / Collapse Rail button).
    public var railKeptCollapsed: Bool {
        !railShown || !railToggleShown
    }

    public var isMaximized: Bool {
        guard let terminal, let area = contentArea else { return false }
        return railKeptCollapsed && TerminalGeometry.covers(terminal, area, fraction: Limits.maximizedCoverage)
    }

    /// For failure messages: what the rail showed.
    public var railSummary: String {
        guard railShown else { return "no rail" }
        return railToggleShown ? "rail with its Expand / Collapse Rail button" : "rail kept collapsed (no toggle)"
    }
}
