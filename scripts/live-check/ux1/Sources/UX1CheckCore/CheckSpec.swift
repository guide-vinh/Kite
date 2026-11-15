import Foundation

/// Which launch of the copy a check runs in. Each session is a fresh launch with fresh preferences.
public enum LaunchSession: String, Sendable, Equatable, CaseIterable {
    /// One window, projects open into it; the fixture login shell defines `claude` only as an alias.
    case oneWindow = "S1"
    /// "Open projects in" = new window (launch argument, not a defaults write): two windows.
    case twoWindows = "S2"
    /// The fixture login shell has no `claude` at all.
    case noAITool = "S3"

    public var summary: String {
        switch self {
        case .oneWindow: "one window, alias-only AI tool"
        case .twoWindows: "two windows (launch argument projects.openTarget = newWindow)"
        case .noAITool: "one window, no AI tool in the login shell"
        }
    }
}

/// One live check of the plan: what it covers, its steps and pass rule, what it cannot do on its own.
public struct CheckSpec: Sendable, Equatable {
    public let id: String
    public let title: String
    public let covers: [String]
    public let session: LaunchSession
    public let steps: String
    public let pass: String
    /// Parts that need a person or a permission (reported as "needs …", never faked).
    public let needs: [String]
    /// The check moves the real pointer (hover and hit-testing need it; LC1 asks to say which).
    public let movesPointer: Bool

    public init(
        id: String, title: String, covers: [String], session: LaunchSession, steps: String, pass: String,
        needs: [String] = [], movesPointer: Bool = true
    ) {
        self.id = id
        self.title = title
        self.covers = covers
        self.session = session
        self.steps = steps
        self.pass = pass
        self.needs = needs
        self.movesPointer = movesPointer
    }
}
