import CoreKit
import Foundation
@testable import Kite
import os
import Testing

/// In-memory `SettingsStore`. Values are JSON-encoded like the real store, so any `Codable` type round-trips.
final class FakeSettingsStore: SettingsStore {
    private let storage = OSAllocatedUnfairLock<[String: Data]>(initialState: [:])
    private let readObserver = OSAllocatedUnfairLock<(@Sendable (String) -> Void)?>(initialState: nil)

    /// Calls `observer` with the key's name on every later read (`nil` stops it): a test can see when code reads a
    /// value, for example the moment a view model's action starts.
    func observeReads(_ observer: (@Sendable (String) -> Void)?) {
        readObserver.withLock { $0 = observer }
    }

    func value<V: Codable & Sendable>(for key: SettingsKey<V>) -> V {
        readObserver.withLock { $0 }?(key.name)
        guard let data = storage.withLock({ $0[key.name] }) else {
            return key.defaultValue
        }
        do {
            return try JSONDecoder().decode(V.self, from: data)
        } catch {
            return key.defaultValue
        }
    }

    func set<V: Codable & Sendable>(_ value: V, for key: SettingsKey<V>) {
        do {
            let data = try JSONEncoder().encode(value)
            storage.withLock { $0[key.name] = data }
        } catch {
            Issue.record("FakeSettingsStore could not encode \(key.name): \(error)")
        }
    }

    /// Whether anything was written under `key`.
    func hasValue(for key: SettingsKey<some Codable & Sendable>) -> Bool {
        storage.withLock { $0[key.name] != nil }
    }

    /// Forgets every stored value, so later `hasValue(for:)` checks see only new writes.
    func removeAll() {
        storage.withLock { $0.removeAll() }
    }
}
