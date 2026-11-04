import CoreKit
import Foundation
@testable import Kite
import Observation

/// Scripted `ProjectRailSource`: open projects in order, each one's git snapshot and terminal activities; records
/// moves (and applies them like the registry) and counts probes.
@MainActor
@Observable
final class FakeProjectRailSource: ProjectRailSource {
    var openProjectURLs: [URL]
    var snapshots: [URL: ProjectRailSnapshot] = [:]
    @ObservationIgnored var activities: [URL: [TerminalForegroundActivity]] = [:]
    @ObservationIgnored private(set) var moves: [(URL, Int)] = []
    @ObservationIgnored private(set) var probeCount = 0

    init(_ urls: [URL]) {
        openProjectURLs = urls
    }

    func railSnapshot(for url: URL) -> ProjectRailSnapshot? {
        guard openProjectURLs.contains(url) else {
            return nil
        }
        return snapshots[url] ?? ProjectRailSnapshot(branch: nil, changedFileCount: 0)
    }

    func terminalActivities(for url: URL) async -> [TerminalForegroundActivity] {
        probeCount += 1
        return activities[url] ?? []
    }

    func moveProject(_ url: URL, by offset: Int) {
        moves.append((url, offset))
        guard let index = openProjectURLs.firstIndex(of: url),
              openProjectURLs.indices.contains(index + offset), offset != 0
        else {
            return
        }
        openProjectURLs.remove(at: index)
        openProjectURLs.insert(url, at: index + offset)
    }
}
