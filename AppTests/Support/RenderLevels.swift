import Foundation

/// The ends of the render matrix a value (or a partial combination of values) belongs to: the combination where every
/// varied axis is at its normal value, the one where every varied axis is at its worst value, both (an axis with one
/// value, or Kite Sky on the theme axis), or neither (a value the reduced matrix drops).
struct RenderLevels: OptionSet, Hashable, Sendable {
    let rawValue: Int

    /// Light, Medium, English, Kite Sky (or the first listed value).
    static let normal = RenderLevels(rawValue: 1 << 0)
    /// Dark, Extra Large, Vietnamese, Kite Sky (or the largest / last listed value).
    static let worst = RenderLevels(rawValue: 1 << 1)
    static let both: RenderLevels = [.normal, .worst]

    /// The levels of `value` on an axis whose normal value is `normal` and whose worst value is `worst`.
    static func of<Value: Equatable>(_ value: Value, normal: Value?, worst: Value?) -> RenderLevels {
        var levels: RenderLevels = []
        if value == normal {
            levels.insert(.normal)
        }
        if value == worst {
            levels.insert(.worst)
        }
        return levels
    }
}
