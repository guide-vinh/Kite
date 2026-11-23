/// The colours of a menu bar row's state chip (step 52): asset colours with light and dark values. Working is the
/// accent's soft fill, Needs you the sun's (the rail's "needs you" family), Idle the quietest (step 52 review: it
/// looked heavier than Working): the glass hover plate with secondary text, Error the error banner's fill with the
/// deleted-status red. `MenuBarChipStyleTests` checks AA contrast.
struct MenuBarChipStyle: Sendable, Equatable {
    let fill: ColorAssetName
    let text: ColorAssetName

    init(_ state: MenuBarSessionState) {
        switch state {
        case .working:
            fill = .accentSoft
            text = .accentText
        case .needsYou:
            fill = .sunFill
            text = .sunText
        case .idle:
            fill = .hoverFill
            text = .secondaryLabel
        case .error:
            fill = .errorBannerBackground
            text = .statusDeletedText
        }
    }
}
