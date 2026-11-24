import Foundation
@testable import Kite
import Testing

/// Step 52, pure: ↑ and ↓ between the menu bar's rows (`MenuBarRowNavigation`).
struct MenuBarRowNavigationTests {
    private let ids = [UUID(), UUID(), UUID()]

    @Test func theArrowsMoveBetweenTheRows() {
        let target = { (current: UUID?, move: MenuBarRowNavigation.Move) in
            MenuBarRowNavigation.target(from: current, move: move, in: ids)
        }
        #expect(target(nil, .down) == ids[0], "↓ from none: the first")
        #expect(target(nil, .up) == ids[2], "↑ from none: the last")
        #expect(target(ids[0], .down) == ids[1])
        #expect(target(ids[1], .up) == ids[0])
        #expect(target(ids[2], .down) == ids[2], "the end stays put")
        #expect(target(ids[0], .up) == ids[0])
        #expect(target(UUID(), .down) == ids[0], "a row that left: start over")
        #expect(MenuBarRowNavigation.target(from: nil, move: .down, in: []) == nil)
    }
}
