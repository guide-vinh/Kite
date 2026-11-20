import SwiftUI

/// A Run section header's trailing icon button (step 47): refresh on Tasks, Run Again on Problems.
struct RunHeaderButton {
    /// The help text and VoiceOver label.
    let title: Text
    let systemImage: String
    var isEnabled = true
    let perform: @MainActor () -> Void
}
