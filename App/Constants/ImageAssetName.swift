/// Names of the images in `Assets.xcassets` (identifiers, not user-facing text). The one place that spells them, as
/// `ColorAssetName` does for colours.
enum ImageAssetName: String, Sendable, CaseIterable {
    /// The menu bar icon with no AI session working or waiting (step 51): a kite outline, a template image.
    case menuBarIdle = "MenuBarIdle"
    /// The menu bar icon while an AI session works: the kite and a small filled dot.
    case menuBarWorking = "MenuBarWorking"
    /// The menu bar icon while an AI session needs the user: the kite and a bell badge.
    case menuBarAttention = "MenuBarAttention"

    /// The menu bar icon of `state`.
    init(menuBar state: MenuBarIconState) {
        switch state {
        case .idle: self = .menuBarIdle
        case .working: self = .menuBarWorking
        case .attention: self = .menuBarAttention
        }
    }
}
