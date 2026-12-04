import CoreKit
import Foundation
import os

/// Debug-only trace of a tab drag (DRAGTABS, the live check DT.pointer): where a drag got to, for
/// `log show --predicate 'category == "dragtabs"'`. Names the step, the strip and the slot only; never a tab's title,
/// path or payload. Release builds log nothing.
struct TabDragTrace {
    private let logger: Logger

    /// The app's logging subsystem: its bundle id (the process name without one).
    static var appSubsystem: String {
        Bundle.main.bundleIdentifier ?? ProcessInfo.processInfo.processName
    }

    init(subsystem: String) {
        logger = Logger(subsystem: subsystem, category: LogCategory.dragTabs.name)
    }

    /// `step` happened ("onDrag begin", "drop entered", …), with an optional strip and slot.
    func note(_ step: StaticString, strip: TabStripDragState.Strip? = nil, slot: Int? = nil) {
        #if DEBUG
            let line = "\(step) strip \(strip.map { "\($0)" } ?? "-") slot \(slot.map(String.init) ?? "-")"
            logger.notice("\(line, privacy: .public)")
        #endif
    }
}
