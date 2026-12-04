import Foundation
@testable import Kite

extension ProjectRailFixture {
    /// The PO's badge mix (RAILBADGE): the rail fixture with the agent mark also on maple-web and SunTrack, and two
    /// changed files in SunTrack, so the current tile and SunTrack (initials) carry the agent mark and two dots and
    /// maple-web the agent mark and two dots too. Polled once.
    static func badgeMix(expanded: Bool = false) async -> ProjectRailFixture {
        let settings = FakeSettingsStore()
        settings.set(expanded, for: AppSettings.projectRailIsExpanded)
        let fixture = ProjectRailFixture(settings: settings)
        let sunTrack = others[1]
        fixture.source.activities[others[0]] = [.running(processNames: ["claude"])]
        fixture.source.activities[sunTrack] = [.running(processNames: ["claude"])]
        fixture.source.snapshots[sunTrack] = ProjectRailSnapshot(branch: "main", changedFileCount: 2)
        await fixture.pollOnce()
        return fixture
    }
}
