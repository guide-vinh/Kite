/// Which names two folders share, and which only one of them has.
public struct FolderPairing: Sendable, Equatable {
    public let common: [String]
    public let onlyInA: [String]
    public let onlyInB: [String]

    public init(namesInA: [String], namesInB: [String]) {
        let setA = Set(namesInA)
        let setB = Set(namesInB)
        common = setA.intersection(setB).sorted()
        onlyInA = setA.subtracting(setB).sorted()
        onlyInB = setB.subtracting(setA).sorted()
    }
}
