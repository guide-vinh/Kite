import CoreKit
import Foundation
import os

/// `SettingsStore` that keeps JSON-encoded values in memory only; nothing is persisted.
///
/// The settings store of the app when it runs under tests (`KITE_UNDER_TEST=1`): the hosted test app
/// never reads or writes the developer's defaults, and nothing it stores outlives the process.
final class InMemorySettingsStore: SettingsStore {
    private let storage = OSAllocatedUnfairLock<[String: Data]>(initialState: [:])
    private let logger: Logger

    init(logger: Logger) {
        self.logger = logger
    }

    func value<V: Codable & Sendable>(for key: SettingsKey<V>) -> V {
        guard let data = storage.withLock({ $0[key.name] }) else {
            return key.defaultValue
        }
        do {
            return try JSONDecoder().decode(V.self, from: data)
        } catch {
            logger.warning("In-memory setting \(key.name, privacy: .public) is unreadable; using its default")
            return key.defaultValue
        }
    }

    func set<V: Codable & Sendable>(_ value: V, for key: SettingsKey<V>) {
        do {
            let data = try JSONEncoder().encode(value)
            storage.withLock { $0[key.name] = data }
        } catch {
            logger.error("Could not encode setting \(key.name, privacy: .public); value not saved")
        }
    }
}
