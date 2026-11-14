import CoreKit
import Foundation
import Observation
import TerminalCore

/// One session's shell integration state on the main actor (brief 49 Peer 1, FR-TERM-19), shared by both engines:
/// decodes the OSC 633 payloads the engine passes on, keeps the status, and reports finished commands.
///
/// Only a session that launched its shell with the wrapper listens: in any other session (`.off`,
/// `.unsupportedShell`) a program printing marks changes nothing. The first valid mark turns `.waiting` into
/// `.active`. Command text and the nonce are never logged.
@MainActor
@Observable
final class ShellIntegrationMonitor {
    private(set) var status: ShellIntegrationStatus {
        didSet {
            if status != oldValue {
                onStatusChange?(status)
            }
        }
    }

    @ObservationIgnored var onStatusChange: (@MainActor (ShellIntegrationStatus) -> Void)?
    @ObservationIgnored var onCommand: (@MainActor (ShellCommand) -> Void)?
    @ObservationIgnored private let decoder: ShellIntegrationDecoder
    @ObservationIgnored private var tracker = ShellCommandTracker()
    @ObservationIgnored private let now: @MainActor () -> Date
    @ObservationIgnored private var hasEnded = false

    /// - Parameters:
    ///   - status: the session's first status (`ShellIntegrationLaunch.plan`).
    ///   - nonce: the launch's nonce; empty when there is no launch.
    ///   - now: the clock for command times (tests pass a fixed one).
    init(status: ShellIntegrationStatus, nonce: String, now: @escaping @MainActor () -> Date = { Date() }) {
        self.status = status
        decoder = ShellIntegrationDecoder(nonce: nonce)
        self.now = now
    }

    /// Whether marks are listened to: the shell was launched with the wrapper and has not ended.
    var isListening: Bool {
        !hasEnded && (status == .waiting || status == .active)
    }

    /// The mark of an OSC 633 payload, or `nil` when it is not valid or this session does not listen.
    func decode(_ payload: ArraySlice<UInt8>) -> ShellIntegrationMark? {
        guard isListening else {
            return nil
        }
        return decoder.decode(number: ShellIntegrationDecoder.shellIntegrationNumber, payload: payload)
    }

    /// Handles a decoded mark: status, then the command it finished.
    func handle(_ mark: ShellIntegrationMark) {
        guard isListening else {
            return
        }
        status = .active
        if let record = tracker.handle(mark, at: now()) {
            onCommand?(ShellCommand(record))
        }
    }

    /// Decodes and handles one OSC 633 payload.
    func receive(_ payload: ArraySlice<UInt8>) {
        if let mark = decode(payload) {
            handle(mark)
        }
    }

    /// The shell ended: a command still running is reported once, without end time or status. Later marks are
    /// ignored.
    func shellEnded() {
        guard isListening else {
            return
        }
        hasEnded = true
        if let record = tracker.shellEnded() {
            onCommand?(ShellCommand(record))
        }
    }
}
