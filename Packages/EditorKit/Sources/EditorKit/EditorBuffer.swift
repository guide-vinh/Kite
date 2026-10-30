import AppKit
import Observation

/// One open document's text: owns the `NSTextStorage` and its `UndoManager`, so a SwiftUI re-render never copies
/// the text, and tracks dirty state.
///
/// Every character edit (typing, paste, undo, redo) increments `changeCount`; `markSaved()` records the saved
/// count. Undoing back to the saved text still counts as a change (the buffer stays dirty) — a deliberate,
/// simple rule. Only `isDirty` is observable, so observers are not invalidated on every keystroke.
@MainActor
@Observable
public final class EditorBuffer {
    /// `true` when the text changed since it was loaded, last saved or replaced.
    public private(set) var isDirty = false

    /// Character edits since the buffer was created (not counting `replaceAll`).
    @ObservationIgnored public private(set) var changeCount = 0
    @ObservationIgnored public let undoManager = UndoManager()
    @ObservationIgnored let storage: NSTextStorage
    @ObservationIgnored private(set) var lineIndex: LineIndex
    /// Font, color and paragraph style of the whole text (set by the editor controller).
    @ObservationIgnored private(set) var baseAttributes: [NSAttributedString.Key: Any] = [:]
    @ObservationIgnored weak var observer: (any EditorBufferObserver)?
    @ObservationIgnored private var savedChangeCount = 0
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
        markSaved(changeCount: changeCount)
    }

    /// Records the text as of `changeCount` as saved (e.g. the count taken when a save started); edits made since
    /// then keep the buffer dirty.
    public func markSaved(changeCount savedCount: Int) {
        savedChangeCount = savedCount
        updateDirty()
    }

    /// Replaces the whole text in one operation (external reload): keeps each view's selection and scroll
    /// position clamped to the new length, clears undo, marks the buffer clean.
    public func replaceAll(with newText: String) {
        let views = attachedTextViews
        let selections = views.map { $0.selectedRanges.map(\.rangeValue) }
        let origins = views.map { $0.enclosingScrollView?.contentView.bounds.origin }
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
        markSaved()
    }

    /// Sets the attributes of the whole text (an attribute-only edit: not a change, no undo entry).
    func applyBaseAttributes(_ attributes: [NSAttributedString.Key: Any]) {
        baseAttributes = attributes
        storage.setAttributes(attributes, range: NSRange(location: 0, length: storage.length))
    }

    private var attachedTextViews: [NSTextView] {
        storage.layoutManagers.compactMap(\.firstTextView)
    }

    private func charactersEdited(range: NSRange, delta: Int) {
        let edit = lineIndex.applyEdit(editedRange: range, changeInLength: delta, in: storage.mutableString)
        if !isReplacingAll {
            changeCount += 1
            updateDirty()
        }
        observer?.buffer(self, didEditLines: edit)
    }

    private func updateDirty() {
        let dirty = changeCount != savedChangeCount
        if dirty != isDirty {
            isDirty = dirty
        }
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
        scrollView.contentView.scroll(to: origin)
        scrollView.reflectScrolledClipView(scrollView.contentView)
    }
}
