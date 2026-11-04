import Foundation
@testable import Kite
import os

/// Records the failures a settings store hands to its `onFailure` sink, in order.
final class SettingsErrorRecorder: Sendable {
    private let storage = OSAllocatedUnfairLock<[SettingsError]>(initialState: [])

    var errors: [SettingsError] {
        storage.withLock { $0 }
    }

    /// The sink to pass as a store's `onFailure`.
    var sink: @Sendable (SettingsError) -> Void {
        { [storage] error in storage.withLock { $0.append(error) } }
    }
}
