/// What a cursor cell shows, read from five probe pixels one device pixel in from each edge and at the centre.
enum DrawnCursorShape: Equatable, CustomStringConvertible {
    case nothing
    case block
    case bar
    case underline
    case hollow
    case unknown(String)

    /// The probe pixels: `true` where the cursor colour is.
    struct Probes: Equatable {
        var centre: Bool
        var left: Bool
        var right: Bool
        var top: Bool
        var bottom: Bool
    }

    init(_ probes: Probes) {
        switch (probes.centre, probes.left, probes.right, probes.top, probes.bottom) {
        case (false, false, false, false, false): self = .nothing
        case (true, true, true, true, true): self = .block
        case (false, true, false, false, false): self = .bar
        case (false, false, false, false, true): self = .underline
        case (false, true, true, true, true): self = .hollow
        default: self = .unknown("\(probes)")
        }
    }

    var description: String {
        switch self {
        case .nothing: "nothing"
        case .block: "block"
        case .bar: "bar"
        case .underline: "underline"
        case .hollow: "hollow"
        case let .unknown(probes): "unknown \(probes)"
        }
    }
}
