import CoreKit
import Foundation
import os

/// `SettingsStore` backed by an injected `UserDefaults`.
///
/// Each value is JSON-encoded and stored as `Data` under `key.name`. A missing or undecodable value
/// yields the key's default. Only key names are logged, never values.
///
/// `@unchecked Sendable`: `UserDefaults` is not annotated `Sendable` in this SDK, but Apple documents it as
/// thread-safe ("The UserDefaults class is thread-safe"). The other stored properties are immutable `let`s of
/// `Sendable` types, and `JSONEncoder`/`JSONDecoder` are created per call, so no state is shared unsafely.
final class UserDefaultsSettingsStore: SettingsStore, @unchecked Sendable {
    private let defaults: UserDefaults
    private let logger: Logger
    private let onFailure: @Sendable (SettingsError) -> Void

    /// `onFailure` receives every read or save failure (in addition to the log line); the app forwards it to
    /// `SettingsErrorCenter.deliver(_:)`. Omitted by tests that do not check failures.
    init(defaults: UserDefaults, logger: Logger, onFailure: @escaping @Sendable (SettingsError) -> Void = { _ in }) {
        self.defaults = defaults
        self.logger = logger
        self.onFailure = onFailure
    }

    func value<V: Codable & Sendable>(for key: SettingsKey<V>) -> V {
        guard let data = defaults.data(forKey: key.name) else {
            return key.defaultValue
        }
        do {
            return try JSONDecoder().decode(V.self, from: data)
        } catch {
            logger.warning("Stored setting \(key.name, privacy: .public) is unreadable; using its default")
            onFailure(.unreadable(key: key.name))
            return key.defaultValue
        }
    }

    func set<V: Codable & Sendable>(_ value: V, for key: SettingsKey<V>) {
        do {
            let data = try JSONEncoder().encode(value)
            defaults.set(data, forKey: key.name)
        } catch {
            logger.error("Could not encode setting \(key.name, privacy: .public); value not saved")
            onFailure(.notSaved(key: key.name))
        }
    }
}
