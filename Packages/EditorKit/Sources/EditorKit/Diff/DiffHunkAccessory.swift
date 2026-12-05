import AppKit

/// What the App shows at the trailing end of one hunk header (HUNKS): its Stage / Unstage / Discard chips. The diff
/// asks for one per hunk on screen, in the last column only (the new side in split), and lays it out with
/// `DiffHunkHeaderLayout`: titled when there is room beside the `@@` text, glyphs only when not.
@MainActor
public protocol DiffHunkAccessory: AnyObject {
    /// Shown as a subview of the column, as tall as the hunk row; it includes its own leading gap and trailing inset.
    var view: NSView { get }
    /// The view's width with titles.
    var fullWidth: CGFloat { get }
    /// The view's width with glyphs only (titles stay in the tooltip and the accessibility label).
    var compactWidth: CGFloat { get }
    var isCompact: Bool { get set }
}

/// Makes the accessory of hunk `index` (the parsed diff's order); `nil` when that hunk has none.
public typealias DiffHunkAccessoryFactory = @MainActor (_ index: Int) -> (any DiffHunkAccessory)?
