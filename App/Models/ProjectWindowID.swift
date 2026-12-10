import Foundation

/// The identity of one project window: the value of the project window scene (`WindowGroup(for:)`). The projects a
/// window holds, and which one is active, live in `ProjectWindowsModel` under this id, so one window can show several
/// projects, one at a time. Persisted in `ProjectWindowRecord`, so Kite's own launch restore and the system's window
/// restoration name the same window (opening an id that already has a window brings that window forward).
struct ProjectWindowID: Codable, Hashable, Sendable {
    let rawValue: UUID

    init(rawValue: UUID = UUID()) {
        self.rawValue = rawValue
    }
}
