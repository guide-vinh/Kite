import AppKit

/// The field editor of a card's query field (`FocusOnAppearTextField`) and of Find in Files' fields
/// (`FindPopupNativeField`): its own, not the window's shared one, with no text checking at all. A query is a file
/// name, a branch, a line number or a glob, never prose, and text checking (spelling,
/// grammar, data detectors, completion, predictions) runs what is pending when the editor gives up the keyboard. On
/// that resign AppKit waited on main for the data detectors scanner, loaded by a lower-QoS thread (a priority
/// inversion the Thread Performance Checker reported as a hang risk, MAINWAIT).
enum QueryFieldEditor {
    @MainActor
    static func make() -> NSTextView {
        let editor = NSTextView(frame: .zero)
        editor.isFieldEditor = true
        editor.allowsUndo = true
        turnOffTextChecking(in: editor)
        return editor
    }

    /// Turns every kind of text checking off in `editor`. The cell sets some of them up again each time editing
    /// begins (`setUpFieldEditorAttributes`), so the field calls this once it has the keyboard.
    @MainActor
    static func turnOffTextChecking(in editor: NSTextView) {
        editor.isContinuousSpellCheckingEnabled = false
        editor.isGrammarCheckingEnabled = false
        editor.isAutomaticSpellingCorrectionEnabled = false
        editor.isAutomaticTextReplacementEnabled = false
        editor.isAutomaticQuoteSubstitutionEnabled = false
        editor.isAutomaticDashSubstitutionEnabled = false
        editor.isAutomaticDataDetectionEnabled = false
        editor.isAutomaticLinkDetectionEnabled = false
        editor.isAutomaticTextCompletionEnabled = false
        editor.inlinePredictionType = .no
        editor.enabledTextCheckingTypes = 0
    }
}
