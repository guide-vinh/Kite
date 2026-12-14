import AppKit

/// What a diff tab keeps while its view comes and goes (like `EditorBuffer` for an editor): the document, the scroll
/// position, and requests made before the view is on screen. The App holds one per diff tab.
@MainActor
public final class DiffViewHandle {
    /// The document shown; setting it updates the view at once, keeping the scroll offset.
    public var document: DiffDocument? {
        didSet {
            observer?.handleDidChangeDocument()
        }
    }

    /// Makes the hunk headers' accessories (the App's Stage / Unstage / Discard chips); `nil`: none. Setting it
    /// rebuilds those on screen.
    public var hunkAccessories: DiffHunkAccessoryFactory? {
        didSet {
            observer?.handleDidChangeAccessories()
        }
    }

    weak var observer: (any DiffViewHandleObserver)?
    /// Scroll origin stored by the view when it goes away.
    var scrollOrigin: CGPoint = .zero
    var isFocusRequested = false
    /// Find action to run once the view is on screen.
    var pendingFindAction: NSTextFinder.Action?

    /// Where ⌘C in the lines puts the selection.
    public var pasteboard = NSPasteboard.general

    public init() {}

    /// How many matches the find bar shows.
    public var findMatchCount: Int {
        observer?.handleFindMatchCount() ?? 0
    }

    /// Gives the view keyboard focus, now or when it appears.
    public func requestFocus() {
        isFocusRequested = true
        observer?.handleDidRequest()
    }

    /// Drops a focus request not applied yet: the keyboard was asked for elsewhere since.
    public func withdrawFocusRequest() {
        isFocusRequested = false
    }

    /// The hunk the keyboard acts on (the parsed diff's order): the one ⌥↓ / ⌥↑ went to last while it is on screen,
    /// else the one at the top of the view. `nil` without a view or hunks.
    public var currentHunk: Int? {
        observer?.handleCurrentHunk()
    }

    /// ⌥↓ / ⌥↑.
    public func goToHunk(_ direction: DiffHunkNavigator.Direction) {
        observer?.handle(goToHunk: direction)
    }

    /// Runs a find action on the column with focus (the first one when none has it), focusing it. In a split diff the
    /// bar and its matches span both columns.
    public func perform(_ action: NSTextFinder.Action) {
        pendingFindAction = action
        isFocusRequested = true
        observer?.handleDidRequest()
    }
}
