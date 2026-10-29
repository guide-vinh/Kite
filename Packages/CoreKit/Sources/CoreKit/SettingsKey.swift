/// A typed settings key: a stable storage name and the value used when nothing (valid) is stored.
public struct SettingsKey<Value: Codable & Sendable>: Sendable {
    /// Stable storage name. Changing it orphans previously stored values.
    public let name: String
    /// Returned when nothing is stored under `name` or the stored value cannot be decoded.
    public let defaultValue: Value

    public init(name: String, defaultValue: Value) {
        self.name = name
        self.defaultValue = defaultValue
    }
}
