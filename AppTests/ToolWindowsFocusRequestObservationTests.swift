@testable import Kite
import Observation
import os
import Testing

/// KX-01: a focus request of one tool window is observed only by the views that read that tool window's request. The
/// sidebar reads the Files and Changes requests (`ToolWindowsViewModel.focus(for:)`); a project switch asks the
/// terminal for the keyboard. With one observed dictionary for all of them, that request invalidated the sidebar and
/// SwiftUI re-diffed every row of the file tree on each switch (`ProjectSwitchCostTests`: median about 150 ms, over
/// the 100 ms budget).
@MainActor
struct ToolWindowsFocusRequestObservationTests {
    /// Whether a request for `requested` is observed by a reader of `read`'s request.
    private func isObserved(reading read: ToolWindow, requesting requested: ToolWindow) -> Bool {
        let toolWindows = ToolWindowsViewModel(store: FakeSettingsStore())
        let changed = OSAllocatedUnfairLock(initialState: false)
        withObservationTracking {
            _ = toolWindows.focusRequest(for: read)
        } onChange: {
            changed.withLock { $0 = true }
        }
        toolWindows.requestFocus(requested)
        return changed.withLock { $0 }
    }

    /// Failed before KX-01 (one `focusRequests` dictionary): every pair was observed.
    @Test(arguments: ToolWindow.allCases)
    func aRequestIsObservedOnlyByItsOwnToolWindowsReaders(requested: ToolWindow) {
        for read in ToolWindow.allCases {
            #expect(
                isObserved(reading: read, requesting: requested) == (read == requested),
                "reading \(read), requesting \(requested)"
            )
        }
    }

    @Test func everyCountIsReportedTogether() {
        let toolWindows = ToolWindowsViewModel(store: FakeSettingsStore())
        toolWindows.requestFocus(.terminal)
        toolWindows.requestFocus(.terminal)
        toolWindows.requestFocus(.changes)
        #expect(toolWindows.focusRequests == [.files: 0, .changes: 1, .run: 0, .sessions: 0, .terminal: 2])
    }
}
