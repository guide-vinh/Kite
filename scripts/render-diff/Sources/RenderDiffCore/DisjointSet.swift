/// Union-find over `0 ..< count` with path halving.
struct DisjointSet {
    private var parents: [Int]

    init(count: Int) {
        parents = Array(0 ..< count)
    }

    mutating func root(of element: Int) -> Int {
        var current = element
        while parents[current] != current {
            parents[current] = parents[parents[current]]
            current = parents[current]
        }
        return current
    }

    mutating func join(_ first: Int, _ second: Int) {
        let firstRoot = root(of: first)
        let secondRoot = root(of: second)
        if firstRoot != secondRoot {
            parents[max(firstRoot, secondRoot)] = min(firstRoot, secondRoot)
        }
    }
}
