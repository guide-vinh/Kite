import Foundation

/// Where the harness posts ⇧⌘G and the Go to sheet's Return (rows L, L2.sfo.panel), as a pure decision.
///
/// HARNESS2: posted to the copy's PID, ⇧⌘G never reached the panel's file browser, which is served by the copy's
/// open-panel service instance (`OpenPanelServiceMatch`). So the first ⇧⌘G still goes to the copy (what ROWL did)
/// and every later one to that service instance, when it was found; else to the copy again.
public enum OpenPanelKeyTarget: Sendable, Equatable {
    case copy
    case panelService

    /// The target of the `number`-th ⇧⌘G (1-based).
    public static func goTo(send number: Int, serviceFound: Bool) -> OpenPanelKeyTarget {
        number > 1 && serviceFound ? .panelService : .copy
    }

    /// The Return after the path went in goes to the service instance when it was found (the Go to sheet lives
    /// there), else to the copy.
    public static func returnKey(serviceFound: Bool) -> OpenPanelKeyTarget {
        serviceFound ? .panelService : .copy
    }
}
