/// The text `render-diff` prints: counts, one line per cluster, outliers, then the files that are not images to
/// compare.
public struct RenderDiffReport: Sendable {
    /// How many names a list of missing or differing files shows before "+N more".
    public static let listedNames = 20
    /// How many families a cluster line names before "+N more".
    public static let listedFamilies = 3

    public let pairing: FolderPairing
    public let results: [String: PairResult]
    public let clustering: ClusterResult

    public init(pairing: FolderPairing, results: [String: PairResult], rule: ClusterRule = .standard) {
        self.pairing = pairing
        self.results = results
        let differences = results.values.compactMap { result -> ImageDifference? in
            if case let .imageDiffers(difference) = result {
                return difference
            }
            return nil
        }
        clustering = DiffClusterer.cluster(differences, rule: rule)
    }

    /// Every shared file identical and no file on one side only.
    public var isClean: Bool {
        pairing.onlyInA.isEmpty && pairing.onlyInB.isEmpty && results.values.allSatisfy { $0 == .identical }
    }

    public var lines: [String] {
        var lines = [countsLine]
        for (index, cluster) in clustering.clusters.enumerated() {
            lines.append(Self.clusterLine(cluster, number: index + 1))
        }
        lines.append("outliers: \(outliers.count)")
        lines += outliers.map { "  \($0)" }
        lines += Self.list("text differs", names(where: { $0 == .textDiffers }))
        lines += Self.list("unreadable", names(where: { $0 == .unreadable }))
        lines += Self.list("only in A", pairing.onlyInA)
        lines += Self.list("only in B", pairing.onlyInB)
        return lines
    }

    var countsLine: String {
        let identical = names(where: { $0 == .identical }).count
        let text = names(where: { $0 == .textDiffers }).count
        let differ = results.count - identical
        return "identical: \(identical), differ: \(differ) (\(differ - text) images, \(text) text), "
            + "only in A: \(pairing.onlyInA.count), only in B: \(pairing.onlyInB.count), "
            + "clusters: \(clustering.clusters.count), outliers: \(outliers.count)"
    }

    /// Single images with their box, then images whose sizes differ (they cannot be compared pixel by pixel).
    var outliers: [String] {
        let single = clustering.outliers.map {
            "\($0.name): box (\($0.box.x),\($0.box.y),\($0.box.width),\($0.box.height)) at \($0.size), "
                + "\($0.changedPixels) px"
        }
        let resized = results.compactMap { name, result -> String? in
            guard case let .sizeMismatch(sizeA, sizeB) = result else { return nil }
            return "\(name): size \(sizeA) in A, \(sizeB) in B"
        }
        return single + resized.sorted()
    }

    static func clusterLine(_ cluster: DiffCluster, number: Int) -> String {
        let families = cluster.families
        var named = families.prefix(listedFamilies).map { "\($0.name) (\($0.count))" }
        if families.count > listedFamilies {
            named.append("+\(families.count - listedFamilies) more")
        }
        return "cluster \(number): \(cluster.members.count) images, box ≈ \(cluster.typicalBox) at \(cluster.size), "
            + "families: \(named.joined(separator: ", ")); e.g. \(cluster.samples.joined(separator: ", "))"
    }

    private func names(where matches: (PairResult) -> Bool) -> [String] {
        results.filter { matches($0.value) }.map(\.key).sorted()
    }

    private static func list(_ title: String, _ names: [String]) -> [String] {
        guard !names.isEmpty else { return [] }
        var lines = ["\(title): \(names.count)"] + names.prefix(listedNames).map { "  \($0)" }
        if names.count > listedNames {
            lines.append("  +\(names.count - listedNames) more")
        }
        return lines
    }
}
