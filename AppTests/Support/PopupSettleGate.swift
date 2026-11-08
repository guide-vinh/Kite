import Observation

/// Holds a popup list in the "card still appearing" state until a test lets it go (`PopupSettleHost`).
@MainActor
@Observable
final class PopupSettleGate {
    var hasSettled = false
}
