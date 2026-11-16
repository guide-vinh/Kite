import CoreGraphics

/// One element of a hosted window's layout, from its AppKit view tree or from a SwiftUI hosting view's accessibility
/// tree (`LayoutElementCollector`). Frames are in window coordinates: points from the top-left corner of the window's
/// frame (title bar included), y down, so they match the rows of `SnapshotRenderer.capture`'s bitmap.
struct LayoutElement: Equatable, Sendable {
    enum Source: String, Equatable, Sendable {
        case appKit
        case swiftUI
    }

    let id: Int
    /// The element it was found under (superview or accessibility parent); `nil` for the window's content view.
    let parentID: Int?
    let source: Source
    /// The accessibility role (`AXStaticText`, `AXButton`, `AXGroup`, …).
    let role: String
    /// The element's text (label, title or string value), empty when it has none.
    let label: String
    let frame: CGRect
    let isEnabled: Bool
    /// An ancestor scrolls (`NSScrollView`, `AXScrollArea`): its content may lie outside the window by design.
    let isInScrollingAncestor: Bool
    /// The part of the window its scrolling ancestors show (their visible rects intersected, window coordinates);
    /// `nil` when no ancestor scrolls. A frame outside it is not on screen: a row scrolled away or a lazy row SwiftUI
    /// keeps unplaced (RV1-P4 pattern 2).
    let visibleRect: CGRect?
    /// The font's point size, when known (AppKit text; SwiftUI does not expose it).
    let fontSize: Double?
    /// The font's weight (`NSFont.Weight` raw value), when known.
    let fontWeight: Double?
    /// The size the element's own cell needs to show all of its text, when known (AppKit text and buttons).
    let fittingSize: CGSize?
    /// A readable path, e.g. `SettingsView > AXGroup > AXStaticText`.
    let path: String

    init(
        id: Int,
        parentID: Int?,
        source: Source,
        role: String,
        label: String,
        frame: CGRect,
        isEnabled: Bool = true,
        isInScrollingAncestor: Bool = false,
        visibleRect: CGRect? = nil,
        fontSize: Double? = nil,
        fontWeight: Double? = nil,
        fittingSize: CGSize? = nil,
        path: String = ""
    ) {
        self.id = id
        self.parentID = parentID
        self.source = source
        self.role = role
        self.label = label
        self.frame = frame
        self.isEnabled = isEnabled
        self.isInScrollingAncestor = isInScrollingAncestor
        self.visibleRect = visibleRect
        self.fontSize = fontSize
        self.fontWeight = fontWeight
        self.fittingSize = fittingSize
        self.path = path.isEmpty ? role : path
    }
}
