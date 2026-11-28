import Foundation

/// When the harness sends ⇧⌘G (Go to Folder) to the copy's open panel (rows L, L2.sfo.panel), as a pure decision.
///
/// ROWL: before, ⇧⌘G went out once, as soon as the panel had an "Open" button, which is the shell's own button and
/// exists before the remote file browser takes keys (`OpenPanelFocus`); the key was lost and the Go to sheet never
/// opened (LC5, LC7: 5 s later the focus was in the browser's AXList, no sheet). Now the first ⇧⌘G waits until the
/// panel takes keys (at most `readyLimit`, then it is sent anyway and the log says so), and ⇧⌘G is sent again, up to
/// `maxSends` times, when no Go to field shows within `fieldWait`.
public struct OpenPanelGoToPolicy: Sendable, Equatable {
    public enum Decision: Sendable, Equatable {
        /// Poll again after `Timing.pollInterval`.
        case wait
        /// Send ⇧⌘G; `ready` says whether the panel took keys at that moment (for the log).
        case send(ready: Bool)
        case giveUp(String)
    }

    public let readyLimit: Duration
    public let fieldWait: Duration
    public let maxSends: Int

    public init(
        readyLimit: Duration = Timing.openPanelReadyWait,
        fieldWait: Duration = Timing.goToFieldWait,
        maxSends: Int = Limits.goToSends
    ) {
        self.readyLimit = readyLimit
        self.fieldWait = fieldWait
        self.maxSends = maxSends
    }

    /// Called while no Go to field has been found. `sinceLastSend` is `nil` before the first ⇧⌘G.
    public func decide(
        focus: OpenPanelFocus,
        sends: Int,
        sinceStart: Duration,
        sinceLastSend: Duration?
    ) -> Decision {
        guard let sinceLastSend else {
            if focus.takesKeys {
                return .send(ready: true)
            }
            return sinceStart >= readyLimit ? .send(ready: false) : .wait
        }
        if sinceLastSend < fieldWait {
            return .wait
        }
        if sends >= maxSends {
            return .giveUp("no Go to field after \(sends) × ⇧⌘G, \(fieldWait) apart")
        }
        return .send(ready: focus.takesKeys)
    }
}
