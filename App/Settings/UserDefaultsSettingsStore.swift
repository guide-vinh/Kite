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

    init(defaults: UserDefaults, logger: Logger) {
        self.defaults = defaults
        self.logger = logger
    }

    func value<V: Codable & Sendable>(for key: SettingsKey<V>) -> V {
        guard let data = defaults.data(forKey: key.name) else {
            return key.defaultValue
        }
        do {
            return try JSONDecoder().decode(V.self, from: data)
        } catch {
            logger.warning("Stored setting \(key.name, privacy: .public) is unreadable; using its default")
            return key.defaultValue
        }
    }

    func set<V: Codable & Sendable>(_ value: V, for key: SettingsKey<V>) {
        do {
            let data = try JSONEncoder().encode(value)
            defaults.set(data, forKey: key.name)
        } catch {
            logger.error("Could not encode setting \(key.name, privacy: .public); value not saved")
        }
    }
}
