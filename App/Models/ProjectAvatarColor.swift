import Foundation

/// The fill of a project's rail avatar: one of seven fixed colours, chosen from the project's canonical path so it is
/// the same on every launch (project rail spec §1). The same fill in light and dark mode; High Contrast draws a darker
/// shade of the same hue (white initials 7:1).
///
/// Stored (the per-project override, `AppSettings.projectRailAvatarColors`) by its stable `name`, never by its `Int`
/// raw value: the raw value only indexes the hash and may change if the cases are reordered.
enum ProjectAvatarColor: Int, CaseIterable, Sendable, Equatable, Codable {
    case sky
    case fern
    case paper
    case dusk
    case violet
    case teal
    case graphite

    /// FNV-1a 64-bit offset basis.
    private static let fnvOffsetBasis: UInt64 = 0xCBF2_9CE4_8422_2325
    /// FNV-1a 64-bit prime.
    private static let fnvPrime: UInt64 = 0x0000_0100_0000_01B3

    /// The colour of the project at `url`: FNV-1a 64 over the UTF-8 of its path (without a trailing "/"), modulo the
    /// number of colours. Never `hashValue` / `Hasher`: those are seeded per launch, so colours would change.
    init(path url: URL) {
        let index = Self.fnv1a(Self.pathKey(of: url)) % UInt64(Self.allCases.count)
        self = Self(rawValue: Int(index)) ?? .sky
    }

    /// The path the colour is computed from: the file URL's path, without the trailing "/" of a folder URL.
    static func pathKey(of url: URL) -> String {
        var path = url.standardizedFileURL.path(percentEncoded: false)
        if path.count > 1, path.hasSuffix("/") {
            path.removeLast()
        }
        return path
    }

    /// FNV-1a 64 of `text`'s UTF-8 bytes.
    static func fnv1a(_ text: String) -> UInt64 {
        text.utf8.reduce(fnvOffsetBasis) { hash, byte in
            (hash ^ UInt64(byte)) &* fnvPrime
        }
    }

    /// The asset colour of this fill.
    var assetName: ColorAssetName {
        switch self {
        case .sky: .railAvatarSky
        case .fern: .railAvatarFern
        case .paper: .railAvatarPaper
        case .dusk: .railAvatarDusk
        case .violet: .railAvatarViolet
        case .teal: .railAvatarTeal
        case .graphite: .railAvatarGraphite
        }
    }

    /// The stable storage name ("sky", "fern", …). Never change one: stored overrides would no longer decode.
    var name: String {
        switch self {
        case .sky: "sky"
        case .fern: "fern"
        case .paper: "paper"
        case .dusk: "dusk"
        case .violet: "violet"
        case .teal: "teal"
        case .graphite: "graphite"
        }
    }

    /// The colour stored as `name`; `nil` for a name this build does not know.
    init?(name: String) {
        guard let color = Self.allCases.first(where: { $0.name == name }) else {
            return nil
        }
        self = color
    }

    init(from decoder: any Decoder) throws {
        let container = try decoder.singleValueContainer()
        let name = try container.decode(String.self)
        guard let color = Self(name: name) else {
            throw DecodingError.dataCorruptedError(
                in: container, debugDescription: "Unknown project avatar colour name"
            )
        }
        self = color
    }

    func encode(to encoder: any Encoder) throws {
        var container = encoder.singleValueContainer()
        try container.encode(name)
    }
}
