/// Receives a buffer's line-level edits and view requests (the editor controller showing the buffer).
@MainActor
protocol EditorBufferObserver: AnyObject {
    /// The buffer's text and line index already reflect the edit; layout managers have not processed it yet.
    func buffer(_ buffer: EditorBuffer, didEditLines edit: LineIndexEdit)
    /// `requestSelection(_:)` or `requestFocus()` was called.
    func bufferDidRequestViewChange(_ buffer: EditorBuffer)
    /// `perform(_:)` was called: applies the line action to the editor's selection; `false` when nothing changed.
    func buffer(_ buffer: EditorBuffer, perform action: EditorLineAction) -> Bool
    /// `selectNextOccurrence()` was called: selects the next occurrence in the editor; `false` when nothing changed.
    func bufferDidRequestNextOccurrence(_ buffer: EditorBuffer) -> Bool
    /// `performFold(_:)` was called: applies the folding command in the editor; `false` when nothing changed.
    func buffer(_ buffer: EditorBuffer, performFold action: EditorFoldAction) -> Bool
    /// The selection and scroll origin the editor shows now.
    var currentViewState: EditorViewState { get }
    /// `requestViewState(_:)` was called: the editor shows the buffer's stored view state.
    func bufferDidRequestViewState(_ buffer: EditorBuffer)
}
