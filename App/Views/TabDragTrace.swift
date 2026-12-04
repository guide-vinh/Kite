import CoreKit
import os

/// Debug-only trace of a tab drag (DRAGTABS, the live check DT.pointer): where a drag got to, for
/// `log show --predicate 'category == "dragtabs"'`. Names the step, the strip and the slot only; never a tab's title,
/// path or payload. Release builds log nothing.
struct TabDragTrace {
    private let logger: Logger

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
