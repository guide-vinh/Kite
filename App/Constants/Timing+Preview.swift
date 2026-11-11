/// Timing of the Markdown preview (step 44 item 7).
extension Timing {
    /// The preview re-renders this long after the last edit: typing stays smooth, a pause shows the result.
    static let markdownPreviewDebounce: Duration = .milliseconds(250)
}
