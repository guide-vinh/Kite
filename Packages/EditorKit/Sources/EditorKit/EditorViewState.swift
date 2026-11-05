import Foundation

/// Where an editor last was in a buffer: its selected ranges and the scroll origin of its clip view.
///
/// `EditorController` stores it in the buffer when it stops showing the buffer and restores it (clamped to the
/// current text) when it shows the buffer again, so switching between documents keeps each one's place.
public struct EditorViewState: Sendable, Equatable {
    /// Selected ranges in UTF-16 offsets (one empty range is the caret).
    public var selectedRanges: [NSRange]
    /// The clip view's bounds origin measured from the text's leading edge (`NSClipView.leadingOrigin`): x = 0 is the
    /// leading edge, whatever the gutter's content inset was when it was taken.
    public var scrollOrigin: CGPoint

    public init(selectedRanges: [NSRange], scrollOrigin: CGPoint) {
        self.selectedRanges = selectedRanges
        self.scrollOrigin = scrollOrigin
    }

    /// The selection clamped to a text of `length` UTF-16 units; a caret at the start when nothing remains.
    func clampedRanges(toLength length: Int) -> [NSRange] {
        let clamped = selectedRanges.map { range in
            let location = min(max(range.location, 0), length)
            return NSRange(location: location, length: min(max(range.length, 0), length - location))
        }
        return clamped.isEmpty ? [NSRange(location: 0, length: 0)] : clamped
    }
}
