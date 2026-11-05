import Foundation

/// The opt-in switches of the session tests, read from the test process environment.
enum SessionRecordingSwitch {
    /// `KITE_RECORD_SESSION=all` records every script; `KITE_RECORD_SESSION=<name>` records one.
    static let recordVariable = "KITE_RECORD_SESSION"
    static let recordAll = "all"
    /// `KITE_UPDATE_SNAPSHOTS=1` rewrites the sequence-inventory goldens.
    static let updateSnapshotsVariable = "KITE_UPDATE_SNAPSHOTS"
    static let updateSnapshotsOn = "1"

    static func isRecordingRequested(_ scriptName: String) -> Bool {
        let value = ProcessInfo.processInfo.environment[recordVariable]
        return value == recordAll || value == scriptName
    }

    static var isSnapshotUpdateRequested: Bool {
        ProcessInfo.processInfo.environment[updateSnapshotsVariable] == updateSnapshotsOn
    }
}
