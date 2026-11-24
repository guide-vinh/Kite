/// Groups changed images into clusters by `ClusterRule` (single linkage); a cluster of one is an outlier.
public enum DiffClusterer {
    public static func cluster(_ differences: [ImageDifference], rule: ClusterRule = .standard) -> ClusterResult {
        var groups: [DiffCluster] = []
        for sameSize in Dictionary(grouping: differences, by: \.size).values {
            groups += link(sameSize, rule: rule)
        }
        let clusters = groups.filter { $0.members.count > 1 }.sorted { lhs, rhs in
            lhs.members.count != rhs.members.count
                ? lhs.members.count > rhs.members.count
                : (lhs.members.first?.name ?? "") < (rhs.members.first?.name ?? "")
        }
        let outliers = groups.filter { $0.members.count == 1 }.flatMap(\.members).sorted { $0.name < $1.name }
        return ClusterResult(clusters: clusters, outliers: outliers)
    }

    private static func link(_ images: [ImageDifference], rule: ClusterRule) -> [DiffCluster] {
        var sets = DisjointSet(count: images.count)
        for first in images.indices {
            for second in images.indices where second > first && rule.joins(images[first], images[second]) {
                sets.join(first, second)
            }
        }
        var byRoot: [Int: [ImageDifference]] = [:]
        for index in images.indices {
            byRoot[sets.root(of: index), default: []].append(images[index])
        }
        return byRoot.values.map { DiffCluster(members: $0) }
    }
}
