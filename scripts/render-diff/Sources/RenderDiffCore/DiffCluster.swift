/// Changed images of one size whose changes sit in about the same place.
public struct DiffCluster: Sendable, Equatable {
    /// How many sample names a cluster line shows.
    public static let sampleCount = 3

    public let members: [ImageDifference]

    /// `members` is not empty and every member has the same size.
    public init(members: [ImageDifference]) {
        self.members = members.sorted { $0.name < $1.name }
    }

    public var size: PixelSize {
        members.first.map(\.size) ?? PixelSize(width: 0, height: 0)
    }

    /// The median of each edge over the members: the typical changed region.
    public var typicalBox: PixelBox {
        let minX = Self.median(members.map(\.box.x))
        let minY = Self.median(members.map(\.box.y))
        let maxX = Self.median(members.map(\.box.maxX))
        let maxY = Self.median(members.map(\.box.maxY))
        return PixelBox(x: minX, y: minY, width: max(1, maxX - minX), height: max(1, maxY - minY))
    }

    /// Families with their image counts, most images first.
    public var families: [(name: String, count: Int)] {
        let counts = Dictionary(grouping: members, by: \.family).mapValues(\.count)
        return counts.map { (name: $0.key, count: $0.value) }
            .sorted { $0.count != $1.count ? $0.count > $1.count : $0.name < $1.name }
    }

    /// Up to `sampleCount` names, one per family first (largest families first), then the rest by name.
    public var samples: [String] {
        var picked = families.prefix(Self.sampleCount).compactMap { family in
            members.first { $0.family == family.name }?.name
        }
        for member in members where picked.count < Self.sampleCount && !picked.contains(member.name) {
            picked.append(member.name)
        }
        return picked
    }

    private static func median(_ values: [Int]) -> Int {
        let sorted = values.sorted()
        return sorted.isEmpty ? 0 : sorted[sorted.count / 2]
    }
}
