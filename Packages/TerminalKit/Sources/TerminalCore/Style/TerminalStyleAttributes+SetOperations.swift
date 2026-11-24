/// Concrete bit operations for the set operations the renderer and the parser use per cell (brief KX-06).
///
/// `OptionSet` gives these as generic protocol-extension defaults. Across a module boundary in an unoptimised (Debug)
/// build they are not specialised: each `contains` went through `isSuperset` → `isSubset` → `intersection` →
/// `formIntersection` with generic metadata lookups, and an array literal through `SetAlgebra.init(arrayLiteral:)`.
/// A Time Profiler run of the project window's terminal stream (`ShellFramePerformanceTests`) found 38 % of the Kite
/// view's main-thread drawing there. These implementations are what the defaults compute, on `rawValue`.
public extension TerminalStyleAttributes {
    init() {
        self.init(rawValue: 0)
    }

    init(arrayLiteral elements: TerminalStyleAttributes...) {
        self.init(rawValue: elements.reduce(0) { $0 | $1.rawValue })
    }

    var isEmpty: Bool {
        rawValue == 0
    }

    func contains(_ member: TerminalStyleAttributes) -> Bool {
        rawValue & member.rawValue == member.rawValue
    }

    func isDisjoint(with other: TerminalStyleAttributes) -> Bool {
        rawValue & other.rawValue == 0
    }

    func isSubset(of other: TerminalStyleAttributes) -> Bool {
        rawValue & other.rawValue == rawValue
    }

    func isSuperset(of other: TerminalStyleAttributes) -> Bool {
        other.isSubset(of: self)
    }

    func union(_ other: TerminalStyleAttributes) -> TerminalStyleAttributes {
        TerminalStyleAttributes(rawValue: rawValue | other.rawValue)
    }

    func intersection(_ other: TerminalStyleAttributes) -> TerminalStyleAttributes {
        TerminalStyleAttributes(rawValue: rawValue & other.rawValue)
    }

    func symmetricDifference(_ other: TerminalStyleAttributes) -> TerminalStyleAttributes {
        TerminalStyleAttributes(rawValue: rawValue ^ other.rawValue)
    }

    func subtracting(_ other: TerminalStyleAttributes) -> TerminalStyleAttributes {
        TerminalStyleAttributes(rawValue: rawValue & ~other.rawValue)
    }

    mutating func formUnion(_ other: TerminalStyleAttributes) {
        self = union(other)
    }

    mutating func formIntersection(_ other: TerminalStyleAttributes) {
        self = intersection(other)
    }

    mutating func formSymmetricDifference(_ other: TerminalStyleAttributes) {
        self = symmetricDifference(other)
    }

    mutating func subtract(_ other: TerminalStyleAttributes) {
        self = subtracting(other)
    }

    @discardableResult
    mutating func insert(
        _ newMember: TerminalStyleAttributes
    ) -> (inserted: Bool, memberAfterInsert: TerminalStyleAttributes) {
        let inserted = !contains(newMember)
        formUnion(newMember)
        return (inserted, newMember)
    }

    @discardableResult
    mutating func remove(_ member: TerminalStyleAttributes) -> TerminalStyleAttributes? {
        let removed = intersection(member)
        subtract(member)
        return removed.isEmpty ? nil : removed
    }

    @discardableResult
    mutating func update(with newMember: TerminalStyleAttributes) -> TerminalStyleAttributes? {
        let old = intersection(newMember)
        formUnion(newMember)
        return old.isEmpty ? nil : old
    }
}
