import CoreGraphics

/// TT.fullscreen (FSBAND): whether one tab-strip element of the copy is fully visible and clickable in full screen.
/// AppKit used to keep the workspace's empty toolbar visible there, in its own full-screen title-bar window, drawn
/// opaque over the content's top row (a 40 pt white band, live check N, IDLE-20261204-2235). The element counts as
/// clear when its frame lies inside the window, an Accessibility hit test at its centre lands on it (or inside it),
/// and no other on-screen window of the copy overlaps it.
public struct FullScreenStrip: Sendable, Equatable {
    /// What was read: the element's name, e.g. "panel pill".
    public let name: String
    /// Global top-left coordinates.
    public let frame: CGRect?
    public let window: CGRect?
    /// The hit test at the frame's centre returned the element or one of its descendants.
    public let hitLandsOnIt: Bool
    /// Bounds of the copy's other on-screen windows (any layer) that overlap the element.
    public let coveringWindows: [CGRect]

    public init(name: String, frame: CGRect?, window: CGRect?, hitLandsOnIt: Bool, coveringWindows: [CGRect]) {
        self.name = name
        self.frame = frame
        self.window = window
        self.hitLandsOnIt = hitLandsOnIt
        self.coveringWindows = coveringWindows
    }

    /// Whether the element lies inside the window (within rounding).
    public var insideWindow: Bool {
        guard let frame, let window else { return false }
        return window.insetBy(dx: -Self.rounding, dy: -Self.rounding).contains(frame)
    }

    public var isClear: Bool {
        insideWindow && hitLandsOnIt && coveringWindows.isEmpty
    }

    /// "panel pill (120,39 110×28) in window (0,33 1512×949): hit lands on it, no window over it".
    public var readout: String {
        let own = frame.map(TerminalGeometry.describe) ?? "no frame"
        let whole = window.map(TerminalGeometry.describe) ?? "no frame"
        let hit = hitLandsOnIt ? "hit lands on it" : "hit lands elsewhere"
        let over = coveringWindows.isEmpty
            ? "no window over it"
            : "under \(coveringWindows.map(TerminalGeometry.describe).joined(separator: ", "))"
        return "\(name) \(own) in window \(whole): \(hit), \(over)"
    }

    private static let rounding: CGFloat = 1
}
