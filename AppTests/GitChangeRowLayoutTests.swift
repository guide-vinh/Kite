import AppKit
import CoreKit
@testable import Kite
import Testing

/// The rule of a Changes row in the real sidebar, read from what `GitChangeRowLine` placed, at Medium and Extra Large,
/// default and minimum sidebar width, hovered and not.
@MainActor
@Suite(.serialized)
struct GitChangeRowLayoutTests {
    /// One window to measure.
    struct Case: Sendable, CustomTestStringConvertible {
        let size: UITextSize
        let sidebar: Double
        let hover: String?

        var testDescription: String {
            "\(size.rawValue) \(sidebar) hover \(hover ?? "none")"
        }
    }

    private typealias Sample = GitChangesSample
    private typealias Placement = GitChangeRowFitProbe.Placement

    private nonisolated static let submodule = "vendor/SwiftTerm"
    private nonisolated static let cases: [Case] = [UITextSize.medium, .extraLarge].flatMap { size in
        [Layout.sidebarDefaultWidth, Layout.sidebarMinWidth].flatMap { width in
            [nil, Sample.statusParser, submodule].map { Case(size: size, sidebar: width, hover: $0) }
        }
    }

    private func id(_ path: String) -> GitChangeRowID {
        GitChangeRowID(section: .unstaged, path: GitRepositoryPath(path))
    }

    private func measure(_ item: Case) async throws -> GitChangeRowFitProbe {
        let probe = GitChangeRowFitProbe()
        var options = BranchSnapshotWindow.Options(size: item.size)
        options.sidebarTab = .changes
        options.status = .success(Sample.all)
        options.sidebarWidth = item.sidebar
        options.hoverRow = item.hover.map(id)
        options.rowFitProbe = probe
        let shot = try #require(await BranchSnapshotWindow(options))
        #expect(await Poll.until { !probe.placements.isEmpty })
        try await Task.sleep(for: SnapshotRenderer.settleTime)
        await shot.close()
        return probe
    }

    /// The rule, for one placed row.
    private func check(_ placed: Placement, _ row: GitChangeRowID, in item: Case) {
        let widths = placed.widths
        let fit = placed.fit
        let label = "\(row) in \(item.testDescription): \(placed)"
        if fit.name < widths.name {
            #expect(fit.path == 0 && fit.tag == 0, "the name gave way first: \(label)")
        }
        if fit.tag == 0, widths.tag > 0 {
            #expect(fit.path == 0, "the tag went before the path: \(label)")
        }
        if fit.path > 0 {
            #expect(fit.path >= min(widths.pathFloor, widths.path), "a sliver of path: \(label)")
        }
        #expect(fit.actions == widths.actions, "the actions keep their room: \(label)")
        let leading = fit.name + (fit.path > 0 ? widths.gap + fit.path : 0)
        let trailing = fit.tag + fit.actions
        #expect(leading + trailing <= placed.available, "parts overlap: \(label)")
    }

    @Test(arguments: cases)
    func everyRowFollowsTheRule(_ item: Case) async throws {
        let probe = try await measure(item)
        #expect(probe.placements.count >= 8, "every row of the sample was placed")
        for (row, placed) in probe.placements {
            check(placed, row, in: item)
        }
        if let hover = item.hover {
            let placed = try #require(probe.placements[id(hover)])
            #expect(placed.fit.actions > 0, "the hovered row shows its actions")
        }
    }

    /// Report defects 2 and 3: the rows that showed "P", "…" or "SwiftTe…" now drop what gives way.
    @Test func theReportedRowsKeepTheirNames() async throws {
        let extraLarge = Case(size: .extraLarge, sidebar: Layout.sidebarDefaultWidth, hover: nil)
        let wide = try await measure(extraLarge)
        let module = try #require(wide.placements[id(Self.submodule)])
        #expect(module.fit.name == module.widths.name, "SwiftTerm whole: \(module)")

        let hovered = Case(size: .medium, sidebar: Layout.sidebarDefaultWidth, hover: Sample.statusParser)
        let parser = try #require(try await measure(hovered).placements[id(Sample.statusParser)])
        #expect(parser.fit.name == parser.widths.name, "StatusParser.swift whole: \(parser)")
        #expect(parser.fit.path == 0 || parser.fit.path >= parser.widths.pathFloor)

        let narrow = Case(size: .extraLarge, sidebar: Layout.sidebarMinWidth, hover: Self.submodule)
        let tight = try await measure(narrow)
        #expect(tight.placements.values.contains { $0.fit.path == 0 && $0.widths.path > 0 }, "a path did drop here")
    }
}
