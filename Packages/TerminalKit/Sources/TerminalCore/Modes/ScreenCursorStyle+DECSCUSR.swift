import Foundation

/// DECSCUSR numbers (xterm `ctlseqs`, VT510 manual): 1 blinking block, 2 steady block, 3 blinking underline,
/// 4 steady underline, 5 blinking bar, 6 steady bar. 0 means "the default" and is resolved by the screen.
extension ScreenCursorStyle {
    private static let shapesInOrder: [ScreenCursorShape] = [.block, .underline, .bar]
    /// Numbers per shape: the blinking one, then the steady one.
    private static let numbersPerShape = 2
    static let firstDECSCUSRNumber = 1
    static let lastDECSCUSRNumber = 6

    /// The style of DECSCUSR `number` (1–6); `nil` for any other number.
    init?(decscusr number: Int) {
        guard (Self.firstDECSCUSRNumber ... Self.lastDECSCUSRNumber).contains(number) else {
            return nil
        }
        let offset = number - Self.firstDECSCUSRNumber
        self.init(
            shape: Self.shapesInOrder[offset / Self.numbersPerShape],
            blinking: offset % Self.numbersPerShape == 0
        )
    }

    /// The DECSCUSR number (1–6) that selects this style; DECRQSS ` q` reports it.
    var decscusrNumber: Int {
        let shapeIndex = Self.shapesInOrder.firstIndex(of: shape) ?? 0
        return Self.firstDECSCUSRNumber + shapeIndex * Self.numbersPerShape + (blinking ? 0 : 1)
    }
}
