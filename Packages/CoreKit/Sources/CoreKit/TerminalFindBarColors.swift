/// The colours of the terminal's find bar as a Floating Glass level-3 card (round 3): the card fill, its 1 pt inner
/// edge, its two shadows (a tight contact shadow and a wide ambient one) and the match count's text, resolved by the
/// app for the window's appearance. UI-framework free, like `TerminalTheme`.
public struct TerminalFindBarColors: Sendable, Equatable {
    /// The card's fill (the app's `ContentBackground`).
    public let fill: TerminalColor
    /// The card's 1 pt inner edge (`PanelStroke`).
    public let stroke: TerminalColor
    /// The contact shadow (`ChipShadow`).
    public let contactShadow: TerminalColor
    /// The ambient shadow (`OverlayShadow`).
    public let ambientShadow: TerminalColor
    /// The match count ("3 of 120", `SecondaryLabel`; the system's secondary label colour is under 4.5:1 on a light
    /// card).
    public let secondaryText: TerminalColor

    public init(
        fill: TerminalColor,
        stroke: TerminalColor,
        contactShadow: TerminalColor,
        ambientShadow: TerminalColor,
        secondaryText: TerminalColor
    ) {
        self.fill = fill
        self.stroke = stroke
        self.contactShadow = contactShadow
        self.ambientShadow = ambientShadow
        self.secondaryText = secondaryText
    }
}
