import Foundation

/// LIVEFREE, `--mode background`: who brought the copy to the front. The run polls the frontmost app; when it turns
/// into the copy within `Timing.focusStealWindow` after one of the harness's own steps, that step took the person's
/// focus (a defect of the route: it should never happen); later than that, the person did it (a click on the copy's
/// window, say), which the run only notes.
public enum FocusStealPolicy {
    public enum Finding: Sendable, Equatable {
        case none
        /// The copy came to the front right after this step.
        case takenBy(String)
        /// The copy came to the front with no step of the harness just before it.
        case byThePerson
    }

    public static func classify(
        wasCopy: Bool, isCopy: Bool, lastStep: String?, sinceLastStep: Duration?,
        window: Duration = Timing.focusStealWindow
    ) -> Finding {
        guard !wasCopy, isCopy else { return .none }
        if let lastStep, let sinceLastStep, sinceLastStep <= window {
            return .takenBy(lastStep)
        }
        return .byThePerson
    }
}
