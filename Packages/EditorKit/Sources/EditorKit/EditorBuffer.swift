import AppKit
import Observation

/// One open document's text: owns the `NSTextStorage` and its `UndoManager`, so a SwiftUI re-render never copies
/// the text, and tracks dirty state.
///
/// Every character edit (typing, paste, undo, redo) increments `changeCount`; `markSaved()` records the saved
/// count and text. The buffer is clean when the count equals the saved one, or when the text equals the saved
/// text again (e.g. after undoing back to it): the text is compared only when the lengths match, so typing does
/// not compare whole documents. Only `isDirty` and `textRevision` are observable, so observers of `isDirty` are not
/// invalidated on every keystroke.
@MainActor
@Observable
public final class EditorBuffer {
    /// `true` when the text changed since it was loaded, last saved or replaced.
    public private(set) var isDirty = false
    /// Incremented on every text change (typing, paste, undo, `replaceAll`). Observable, for a live view of the text
    /// (the Markdown preview); only observers that read it are invalidated per keystroke.
    public private(set) var textRevision = 0

    /// Character edits since the buffer was created (not counting `replaceAll`).
    @ObservationIgnored public private(set) var changeCount = 0
    @ObservationIgnored public let undoManager = UndoManager()
    /// The selection and scroll position an editor last had in this buffer; `nil` until an editor stopped showing
    /// it. Written and restored by `EditorController`, so each document keeps its place across editor switches.
    @ObservationIgnored public internal(set) var viewState: EditorViewState?
    /// A selection waiting to be shown by the editor showing this buffer (`requestSelection(_:)`).
    @ObservationIgnored var pendingSelection: NSRange?
    /// Keyboard focus was requested for the editor showing this buffer and not given yet (`requestFocus()`).
    @ObservationIgnored public internal(set) var isFocusRequested = false
    @ObservationIgnored let storage: NSTextStorage
    @ObservationIgnored private(set) var lineIndex: LineIndex
    /// Font, color and paragraph style of the whole text (set by the editor controller).
    @ObservationIgnored private(set) var baseAttributes: [NSAttributedString.Key: Any] = [:]
    @ObservationIgnored weak var observer: (any EditorBufferObserver)?
    /// The folded regions (per open document, kept while it is open; never saved): moved with their text on every
    /// edit, dropped when an edit touches them (`FoldSet.applyEdit`).
    @ObservationIgnored var folds = FoldSet()
    /// Ranges (in the current text) of folds an edit dropped that an editor still has to lay out again
    /// (`EditorFolding.relayoutDroppedFolds`); edits made through the editor unfold before they happen instead.
    @ObservationIgnored var droppedFoldRanges: [Range<Int>] = []
    @ObservationIgnored private var savedChangeCount = 0
    /// The text as last loaded, saved or replaced; `nil` when unknown (saved at an older change count without it).
    @ObservationIgnored private var savedText: String?
    /// `savedText`'s length in UTF-16 code units (the storage's unit), so most edits are decided without comparing.
    @ObservationIgnored private var savedLength = 0
    @ObservationIgnored private var isReplacingAll = false
    @ObservationIgnored private let editRelay = TextStorageEditRelay()

    /// A buffer holding `text` (`\n` line breaks), clean.
    public init(text: String) {
        storage = NSTextStorage(string: text)
        lineIndex = LineIndex(text: storage.mutableString)
        editRelay.onCharactersEdited = { [weak self] range, delta in
            self?.charactersEdited(range: range, delta: delta)
        }
        storage.delegate = editRelay
        recordSavedText(text)
    }

    /// The current contents (`\n` line breaks). Copies the text; do not call on every keystroke.
    public var text: String {
        storage.string
    }

    /// Number of lines (a text ending with `\n` has an empty last line).
    public var lineCount: Int {
        lineIndex.lineCount
    }

    /// Records the current text as saved (clean).
    public func markSaved() {
        markSaved(changeCount: changeCount, text: currentTextCopy)
    }

    /// Records the text as of `changeCount` as saved (e.g. the count taken when a save started); edits made since
    /// then keep the buffer dirty. Pass the `text` that was saved, so undoing back to it makes the buffer clean;
    /// without it only the change count decides.
    /// Typing after a save starts a new undo step, so one undo returns exactly to the saved text.
    public func markSaved(changeCount savedCount: Int, text savedText: String? = nil) {
        savedChangeCount = savedCount
        recordSavedText(savedText)
        for view in attachedTextViews {
            view.breakUndoCoalescing()
        }
        updateDirty()
    }

    /// Replaces the whole text in one operation (external reload): keeps each view's selection and scroll
    /// position clamped to the new length, clears undo, marks the buffer clean.
    public func replaceAll(with newText: String) {
        let views = attachedTextViews
        folds.removeAll() // A reload shows another text: no fold survives it.
        let selections = views.map { $0.selectedRanges.map(\.rangeValue) }
        let origins = views.map { $0.enclosingScrollView?.contentView.leadingOrigin }
        isReplacingAll = true
        storage.beginEditing()
        storage.replaceCharacters(in: NSRange(location: 0, length: storage.length), with: newText)
        storage.setAttributes(baseAttributes, range: NSRange(location: 0, length: storage.length))
        storage.endEditing()
        isReplacingAll = false
        for (index, view) in views.enumerated() {
            restore(view, selection: selections[index], origin: origins[index])
        }
        undoManager.removeAllActions()
        markSaved(changeCount: changeCount, text: newText)
    }

    /// Sets the attributes of the whole text (an attribute-only edit: not a change, no undo entry).
    func applyBaseAttributes(_ attributes: [NSAttributedString.Key: Any]) {
        baseAttributes = attributes
        storage.setAttributes(attributes, range: NSRange(location: 0, length: storage.length))
    }

    /// Changes only the text color of the whole text (a palette change that keeps the font): unlike
    /// `applyBaseAttributes`, it does not touch the font or paragraph style.
    func applyBaseForeground(_ color: NSColor) {
        baseAttributes[.foregroundColor] = color
        storage.addAttribute(.foregroundColor, value: color, range: NSRange(location: 0, length: storage.length))
    }

    var attachedTextViews: [NSTextView] {
        storage.layoutManagers.compactMap(\.firstTextView)
    }

    private func charactersEdited(range: NSRange, delta: Int) {
        let edit = lineIndex.applyEdit(editedRange: range, changeInLength: delta, in: storage.mutableString)
        moveFolds(editedRange: range, delta: delta)
        if !isReplacingAll {
            changeCount += 1
            updateDirty()
        }
        textRevision += 1
        observer?.buffer(self, didEditLines: edit)
    }

    private func moveFolds(editedRange range: NSRange, delta: Int) {
        guard !folds.isEmpty else {
            return
        }
        let old = range.location ..< NSMaxRange(range) - delta
        droppedFoldRanges += folds.applyEdit(replacing: old, newLength: range.length).map {
            min($0.lowerBound, old.lowerBound) ..< max($0.upperBound + delta, NSMaxRange(range))
        }
    }

    private func updateDirty() {
        let dirty = changeCount != savedChangeCount && !matchesSavedText
        if dirty != isDirty {
            isDirty = dirty
        }
    }

    /// An immutable copy of the current text (the storage's string is mutable).
    private var currentTextCopy: String {
        NSString(string: storage.mutableString) as String
    }

    private func recordSavedText(_ text: String?) {
        savedText = text
        savedLength = text?.utf16.count ?? 0
    }

    /// Whether the current text equals the saved text; compares contents only when the lengths match.
    private var matchesSavedText: Bool {
        guard let savedText, storage.length == savedLength else {
            return false
        }
        return storage.mutableString.isEqual(to: savedText)
    }

    private func restore(_ view: NSTextView, selection: [NSRange], origin: NSPoint?) {
        let length = storage.length
        let clamped = selection.map { range in
            let location = min(range.location, length)
            return NSValue(range: NSRange(location: location, length: min(range.length, length - location)))
        }
        view.selectedRanges = clamped.isEmpty ? [NSValue(range: NSRange(location: 0, length: 0))] : clamped
        guard let origin, let scrollView = view.enclosingScrollView else {
            return
        }
        scrollView.contentView.scroll(toLeadingOrigin: origin)
    }
}
