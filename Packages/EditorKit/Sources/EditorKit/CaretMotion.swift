import Foundation

/// The caret moves of a multi-caret editor (arrow keys, ⌥-arrows, ⌘-arrows, with or without ⇧). Horizontal moves
/// are pure (`target(of:from:in:)`); up and down need the layout, so the text view passes them in.
enum CaretMotion: Equatable, Sendable {
    case left
    case right
    case wordLeft
    case wordRight
    /// The start of the caret's line (`\n`-separated; with soft wrap, not the start of the visual line).
    case lineStart
    /// The end of the caret's line, before its line break.
    case lineEnd
    case up
    case down

    /// `caret` moved: its head moves (`extending`, ⇧) or the caret moves as a whole. Without ⇧, ← and → on a selection
    /// collapse it to its start or end. `vertical(offset, isDown)` is the offset one visual line above or below.
    func moved(_ caret: Caret, extending: Bool, in text: NSString, vertical: (Int, Bool) -> Int) -> Caret {
        if !extending, !caret.isEmpty {
            switch self {
            case .left: return Caret(at: caret.start)
            case .right: return Caret(at: caret.end)
            default: break
            }
        }
        let target: Int = switch self {
        case .up: vertical(caret.head, false)
        case .down: vertical(caret.head, true)
        default: Self.target(of: self, from: caret.head, in: text)
        }
        return extending ? Caret(anchor: caret.anchor, head: target) : Caret(at: target)
    }

    /// Where a horizontal move from `offset` lands.
    static func target(of motion: CaretMotion, from offset: Int, in text: NSString) -> Int {
        switch motion {
        case .left:
            offset > 0 ? text.rangeOfComposedCharacterSequence(at: offset - 1).location : 0
        case .right:
            offset < text.length ? NSMaxRange(text.rangeOfComposedCharacterSequence(at: offset)) : text.length
        case .wordLeft:
            wordBoundary(from: offset, in: text, forward: false)
        case .wordRight:
            wordBoundary(from: offset, in: text, forward: true)
        case .lineStart:
            CaretEditing.lineStart(of: offset, in: text)
        case .lineEnd:
            lineEnd(of: offset, in: text)
        case .up, .down:
            offset
        }
    }

    /// Skips the non-word units next to `offset`, then the word after them (as ⌥← / ⌥→).
    private static func wordBoundary(from offset: Int, in text: NSString, forward: Bool) -> Int {
        var position = offset
        let step = forward ? 1 : -1
        func unit() -> UInt16? {
            let index = forward ? position : position - 1
            return index >= 0 && index < text.length ? text.character(at: index) : nil
        }
        while let current = unit(), !CodeUnit.isIdentifierPart(current) {
            position += step
        }
        while let current = unit(), CodeUnit.isIdentifierPart(current) {
            position += step
        }
        return position
    }

    private static func lineEnd(of offset: Int, in text: NSString) -> Int {
        let after = text.range(of: "\n", options: .literal, range: NSRange(
            location: offset,
            length: text.length - offset
        ))
        return after.location == NSNotFound ? text.length : after.location
    }
}
