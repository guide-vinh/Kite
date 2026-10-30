/// Receives a buffer's line-level edits (the editor controller showing the buffer).
@MainActor
protocol EditorBufferObserver: AnyObject {
    /// The buffer's text and line index already reflect the edit; layout managers have not processed it yet.
    func buffer(_ buffer: EditorBuffer, didEditLines edit: LineIndexEdit)
}
