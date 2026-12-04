/// The SPLIT checks (`SP.*`): the editor area split into two side-by-side panes.
@MainActor
enum SplitGroup {
    static func checks() -> [any Check] {
        [SplitKeysCheck(), SplitEdgeCheck(), SplitRelaunchCheck()]
    }
}
