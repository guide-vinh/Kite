/// Number of commits the local branch is ahead of and behind its upstream.
public struct GitAheadBehind: Sendable, Equatable {
    public var ahead: Int
    public var behind: Int

    public init(ahead: Int, behind: Int) {
        self.ahead = ahead
        self.behind = behind
    }
}
