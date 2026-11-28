import ApplicationServices
import LiveCheckCore

/// `ax-smoke` (LC8), read-only: in the copy's project window for `title`, the `projectSlot.host` (the kept-alive
/// project's `NSHostingView`), what reading its children answered, and whether the rail ("Projects") is found under it.
@MainActor
struct AXSlotProbe {
    /// `ProjectSlotHost.hostIdentifier` in the app.
    static let hostIdentifier = "projectSlot.host"

    struct Reading {
        var windowSeen = false
        var hostSeen = false
        var hostChildrenCode = AXErrorText.success
        var hostChildren = 0
        var railSeen = false
    }

    let pid: pid_t
    let title: String

    func read() -> Reading {
        var reading = Reading()
        guard let window = AXElement.application(pid: pid).windows.first(where: { $0.title == title }) else {
            return reading
        }
        reading.windowSeen = true
        let query = AXQuery(identifier: Self.hostIdentifier)
        guard let host = AXSearch.first(query, under: window, maxDepth: Limits.axSmokeHostDepth) else {
            return reading
        }
        reading.hostSeen = true
        let children = host.childrenReading
        reading.hostChildrenCode = children.error.rawValue
        reading.hostChildren = children.elements.count
        reading.railSeen = AXSearch.first(AXQuery(label: V1Labels.rail), under: host) != nil
        return reading
    }
}
