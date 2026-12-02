import Foundation
@testable import Kite

extension ProjectRailFixture {
    /// The PO's badge mix (RAILBADGE): the rail fixture with the agent mark also on maple-web and SwiftTerm, and two
    /// changed files in SwiftTerm, so the current tile and SwiftTerm (initials) carry the agent mark and two dots and
    /// maple-web the agent mark and two dots too. Polled once.
    static func badgeMix(expanded: Bool = false) async -> ProjectRailFixture {
        let settings = FakeSettingsStore()
        settings.set(expanded, for: AppSettings.projectRailIsExpanded)
        let fixture = ProjectRailFixture(settings: settings)
        let swiftTerm = others[1]
        fixture.source.activities[others[0]] = [.running(processNames: ["claude"])]
        fixture.source.activities[swiftTerm] = [.running(processNames: ["claude"])]
        fixture.source.snapshots[swiftTerm] = ProjectRailSnapshot(branch: "main", changedFileCount: 2)
        await fixture.pollOnce()
        return fixture
    }
}
