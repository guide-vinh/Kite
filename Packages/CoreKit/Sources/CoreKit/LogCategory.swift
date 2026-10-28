/// A logging category. Each kit declares exactly one category in its own module.
public struct LogCategory: Sendable, Hashable {
    public let name: String

    public init(name: String) {
        self.name = name
    }
}
