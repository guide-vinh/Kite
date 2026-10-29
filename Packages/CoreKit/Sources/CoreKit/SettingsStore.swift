/// Typed, persistent key-value settings.
///
/// Reads never fail: a missing or undecodable value yields `key.defaultValue`.
/// Implementations log failures instead of throwing (never logging the values themselves).
public protocol SettingsStore: Sendable {
    func value<V: Codable & Sendable>(for key: SettingsKey<V>) -> V
    func set<V: Codable & Sendable>(_ value: V, for key: SettingsKey<V>)
}
