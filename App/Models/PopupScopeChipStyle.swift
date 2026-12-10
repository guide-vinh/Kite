/// Search Everywhere's scope chips (All, Files, Actions, Settings; Floating Glass round 3 item 1) in the same language
/// as the Find option toggles: the selected scope is an "on" icon button (`IconButtonState.on`: `AccentSoft` plate,
/// `AccentText` label), the others rest (no plate, `SecondaryLabel`). High Contrast keeps the same tokens:
/// `AccentText` on `AccentSoft` over the popup card measures 7.72:1 (light) and 9.44:1 (dark) there, above its 7:1
/// text target (`themes.py`, `SearchContrastPairs`). Pure (`PopupScopeChipStyleTests`).
enum PopupScopeChipStyle {
    /// The chip's state: on when selected, at rest otherwise.
    static func state(isSelected: Bool) -> IconButtonState {
        IconButtonState.resolve(isOn: isSelected, isHovered: false, isPressed: false)
    }

    /// The chip's plate on the popup card (an opaque panel), or `nil` for none.
    static func fill(isSelected: Bool) -> ColorAssetName? {
        state(isSelected: isSelected).fill(on: .panel)
    }

    /// The label's colour.
    static func label(isSelected: Bool) -> ColorAssetName {
        state(isSelected: isSelected).glyph
    }
}
