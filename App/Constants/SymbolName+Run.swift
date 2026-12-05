/// SF Symbols of the Run segment (step 47).
extension SymbolName {
    /// A Makefile target's row.
    static let runTaskMake = "hammer"
    /// A package script's row.
    static let runTaskScript = "shippingbox"
    /// A Swift package task's row.
    static let runTaskSwift = "swift"
    /// A task row's Run button.
    static let runTask = "play.fill"
    /// The Tasks header's refresh button (detect the tasks again) and the Problems header's Run Again button: one
    /// glyph for both header buttons (POL1, ADR 2026-11-24).
    static let runRefresh = "arrow.clockwise"
    /// The Problems header's Stop while the latest run runs (AUDIT3 RN6).
    static let runStop = "stop.fill"
    /// A manifest that gave no tasks (its message follows).
    static let runSourceFailure = "exclamationmark.triangle"
    /// The note that automatic problems need shell integration.
    static let runNeedsIntegration = "info.circle"
    /// Problem severities.
    static let problemError = "xmark.octagon.fill"
    static let problemWarning = "exclamationmark.triangle.fill"
    static let problemNote = "info.circle.fill"
}
