/// Reopen Closed Tab (REOPENTAB): a buffer asked its editor to show the place it stores now.
extension EditorController {
    func bufferDidRequestViewState(_: EditorBuffer) {
        restoreViewState()
    }
}
