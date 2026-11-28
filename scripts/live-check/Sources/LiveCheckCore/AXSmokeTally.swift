import Foundation

/// What one fresh launch of `ax-smoke` (LC8) read in the background: whether the project window showed, whether its
/// `projectSlot.host` was found and what reading its children answered, whether the rail ("Projects") was seen
/// through that host, and how long that took.
public struct AXSmokeLaunch: Sendable, Equatable {
    public let index: Int
    public let pid: Int32
    public let enhancedUIOn: Bool
    public let windowSeen: Bool
    public let hostSeen: Bool
    /// The `AXError` raw value of the host's `AXChildren` read (0 when no host was seen).
    public let hostChildrenCode: Int32
    public let hostChildren: Int
    public let railSeen: Bool
    public let elapsedMilliseconds: Int

    public init(
        index: Int, pid: Int32, enhancedUIOn: Bool, windowSeen: Bool, hostSeen: Bool, hostChildrenCode: Int32,
        hostChildren: Int, railSeen: Bool, elapsedMilliseconds: Int
    ) {
        self.index = index
        self.pid = pid
        self.enhancedUIOn = enhancedUIOn
        self.windowSeen = windowSeen
        self.hostSeen = hostSeen
        self.hostChildrenCode = hostChildrenCode
        self.hostChildren = hostChildren
        self.railSeen = railSeen
        self.elapsedMilliseconds = elapsedMilliseconds
    }

    public var line: String {
        let verdict = railSeen ? "PASS" : "FAIL"
        return "\(verdict) | launch \(index) | pid \(pid) | enhanced UI \(enhancedUIOn ? "on" : "off") | window "
            + "\(windowSeen ? "seen" : "not seen") | slot host \(hostSeen ? "seen" : "not seen"), children "
            + "\(hostChildren) (\(AXErrorText.name(hostChildrenCode))) | rail through the host "
            + "\(railSeen ? "seen" : "not seen") after \(elapsedMilliseconds) ms"
    }
}

/// The launches of one `ax-smoke` run and its verdict: every launch must see the rail through the slot host.
public struct AXSmokeTally: Sendable, Equatable {
    /// The fixture project each launch opens.
    public static let fixture = "in-sync"

    public let launches: [AXSmokeLaunch]

    public init(launches: [AXSmokeLaunch]) {
        self.launches = launches
    }

    public var railSeenCount: Int {
        launches.filter(\.railSeen).count
    }

    public var summary: String {
        "ax-smoke: rail seen through the slot host in \(railSeenCount) of \(launches.count) fresh launches"
    }

    public var exitStatus: RunExitStatus {
        !launches.isEmpty && railSeenCount == launches.count ? .success : .checkFailed
    }
}
