import Foundation
@testable import Kite
import Testing

/// `ProjectActivationOrder`: most recently activated first, in memory.
struct ProjectActivationOrderTests {
    private static let one = URL(filePath: "/p/one", directoryHint: .isDirectory)
    private static let two = URL(filePath: "/p/two", directoryHint: .isDirectory)
    private static let three = URL(filePath: "/p/three", directoryHint: .isDirectory)
    private static let rail = [one, two, three]

    @Test func activationMovesToTheFront() {
        var order = ProjectActivationOrder()
        order.activate(Self.two)
        order.activate(Self.three)
        order.activate(Self.two)
        #expect(order.ordered(Self.rail) == [Self.two, Self.three, Self.one])
        #expect(order.recentFirst == [Self.two, Self.three])
    }

    @Test func aClosedProjectDropsOut() {
        var order = ProjectActivationOrder()
        order.activate(Self.one)
        order.activate(Self.two)
        order.remove(Self.two)
        #expect(order.recentFirst == [Self.one])
        #expect(order.ordered(Self.rail) == [Self.one, Self.two, Self.three], "reopened: back to rail order")
    }

    @Test func aProjectThatIsNoLongerOpenIsNotListed() {
        var order = ProjectActivationOrder()
        order.activate(Self.three)
        #expect(order.ordered([Self.one, Self.two]) == [Self.one, Self.two])
    }

    @Test func unknownFallsBackToRailOrder() {
        #expect(ProjectActivationOrder().ordered(Self.rail) == Self.rail)
    }
}
