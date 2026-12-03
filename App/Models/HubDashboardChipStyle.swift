/// The colours of a Coordinator dashboard state chip (HUBV2): the sessions board's chip colours for the live states
/// (`MenuBarChipStyle`), Blocked in Error's colours, Not open a quiet outline. Every chip is drawn on an opaque
/// `base` first, so the plate under it (the selected row's raised plate, a decision card's sun fill) never lowers its
/// contrast: the mockup's Working chip on the dark selected row measured 4.28:1. `HubDashboardChipStyleTests` checks
/// AA (4.5:1) on every plate, every theme, light and dark.
struct HubDashboardChipStyle: Sendable, Equatable {
    let fill: ColorAssetName
    let text: ColorAssetName
    /// Drawn under `fill`: the panel's own surface.
    let base: ColorAssetName = .contentBackground
    /// Not open: no fill of its own, an outline in `.separator`.
    let isOutlined: Bool

    init(_ state: HubSupervisorState) {
        let live: MenuBarSessionState? = switch state {
        case let .working(progress): .working(progress: progress)
        case .needsYou: .needsYou(reason: nil)
        case .idle: .idle
        case .blocked: .error
        case .notOpen: nil
        }
        if let live {
            let style = MenuBarChipStyle(live)
            fill = style.fill
            text = style.text
            isOutlined = false
        } else {
            fill = .contentBackground
            text = .secondaryLabel
            isOutlined = true
        }
    }
}
