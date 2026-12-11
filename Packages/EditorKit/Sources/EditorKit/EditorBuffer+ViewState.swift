/// The place (selection and scroll origin) a buffer is shown at, read and set from outside the editor: Reopen Closed
/// Tab (REOPENTAB) keeps a closed tab's place and gives it to the new buffer of the reopened tab.
public extension EditorBuffer {
    /// The place the editor showing this buffer shows now; without one, the place the last editor left (`viewState`);
    /// `nil` when no editor has shown the buffer yet.
    var shownViewState: EditorViewState? {
        observer?.currentViewState ?? viewState
    }

    /// Shows the buffer at `state` (the selection clamped to the text): at once in the editor showing it, else in the
    /// next editor to show it. A later `requestSelection(_:)` wins over it, as over any stored place.
    func requestViewState(_ state: EditorViewState) {
        viewState = state
        observer?.bufferDidRequestViewState(self)
    }
}
