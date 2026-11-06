/// A cell colour in the replay comparison's common model (brief T16 B2): the terminal default, a palette index or
/// RGB. Both emulators' colour types are mapped onto it.
enum ReplayColor: Equatable, Sendable, CustomStringConvertible {
    case `default`
    case indexed(UInt8)
    case rgb(red: UInt8, green: UInt8, blue: UInt8)

    var description: String {
        switch self {
        case .default: "default"
        case let .indexed(index): "index \(index)"
        case let .rgb(red, green, blue): "rgb \(red),\(green),\(blue)"
        }
    }
}
