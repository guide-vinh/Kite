import Foundation
import LiveCheckCore

/// Thrown while a check runs (by `CheckWatch` or `FocusRegainer`) when it must stop and start again later: the screen
/// locked or the copy lost focus (`CheckInterruption`), or a socket of the copy stops the whole run (`network`).
struct CheckInterrupted: Error, LocalizedError {
    enum Kind: Equatable {
        case interruption(CheckInterruption)
        /// `NetworkAssert.violation` text.
        case network(String)
    }

    let kind: Kind

    var errorDescription: String? {
        switch kind {
        case let .interruption(interruption): interruption.summary
        case let .network(reason): reason
        }
    }
}
