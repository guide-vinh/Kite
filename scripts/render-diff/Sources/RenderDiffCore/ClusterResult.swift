/// What `DiffClusterer` found.
public struct ClusterResult: Sendable, Equatable {
    /// Clusters of two or more images, largest first.
    public let clusters: [DiffCluster]
    /// Images that joined no other, by name.
    public let outliers: [ImageDifference]

    public init(clusters: [DiffCluster], outliers: [ImageDifference]) {
        self.clusters = clusters
        self.outliers = outliers
    }
}
