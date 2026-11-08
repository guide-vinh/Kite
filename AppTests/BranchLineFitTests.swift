import AppKit
import CoreKit
@testable import Kite
import Testing

/// The branch line gives things up in order: in the real sidebar, read from where `ViewThatFits` placed it.
@MainActor
@Suite(.serialized)
struct BranchLineFitTests {
    private static let feature = GitHead.branch(name: "feature/project-rail", oid: "1a2b3c4d5e6f")
    private static let detached = GitHead.detached(oid: "9c1d2e3f4a5b")
    private static let unborn = GitHead.unborn(name: "main")
    private static let hash = "9c1d2e3"
    private nonisolated static let wide = 340.0
    private nonisolated static let extraLargeDefault = 338.0
    private nonisolated static let extraLargeMinimum = 286.0
    private nonisolated static let sizes: [UITextSize] = [.medium, .extraLarge]

    /// The width of `text` in the line's font at `size`.
    private func width(of text: String, at size: UITextSize) -> CGFloat {
        let points = Typography.sidebarBranchLineSize * size.scale.factor
        let font = NSFont.systemFont(ofSize: points, weight: .medium)
        return (text as NSString).size(withAttributes: [.font: font]).width
    }

    private func measure(
        _ head: GitHead,
        operation: GitOperation,
        size: UITextSize,
        sidebar: Double
    ) async throws -> BranchLineFitProbe {
        let probe = BranchLineFitProbe()
        var options = BranchSnapshotWindow.Options(size: size)
        options.status = .success(BranchSnapshotWindow.status(head: head, operation: operation))
        options.sidebarWidth = sidebar
        options.fitProbe = probe
        let shot = try #require(await BranchSnapshotWindow(options))
        #expect(await Poll.until { probe.fit != nil })
        try await Task.sleep(for: SnapshotRenderer.settleTime)
        await shot.close()
        return probe
    }

    private func head(_ kind: BranchLineFitCase.Head) -> GitHead {
        switch kind {
        case .branch: Self.feature
        case .detached: Self.detached
        case .unborn: Self.unborn
        }
    }

    /// Every head, operation and size at both widths: the chosen step, and the default width never reads worse.
    @Test(arguments: BranchLineFitCase.table)
    func theLineGivesUpInOrder(_ item: BranchLineFitCase) async throws {
        let wide = try await measure(
            head(item.head), operation: item.operation, size: item.size,
            sidebar: Layout.sidebarDefaultWidth(at: item.size.scale)
        )
        let narrow = try await measure(
            head(item.head), operation: item.operation, size: item.size,
            sidebar: Layout.sidebarMinimumWidth(at: item.size.scale)
        )
        #expect(wide.fit == item.atDefault, "\(item) default: \(wide.titleWidth)")
        #expect(narrow.fit == item.atNarrow, "\(item) narrow: \(narrow.titleWidth)")
        let steps = item.head.steps
        let rank = try (#require(wide.fit.flatMap(steps.firstIndex)), #require(narrow.fit.flatMap(steps.firstIndex)))
        #expect(rank.0 <= rank.1, "\(item): the default width gave up more")
        if wide.fit?.showsPill == narrow.fit?.showsPill {
            #expect(wide.titleWidth >= narrow.titleWidth - 1, "\(item): the default width has the narrower title")
        }
    }

    @Test(arguments: [GitOperation.merging, .rebasing], [BranchLineFitCase.Head.branch, .detached, .unborn])
    func thePillStaysAtMediumDefaultWidth(operation: GitOperation, kind: BranchLineFitCase.Head) async throws {
        let probe = try await measure(
            head(kind), operation: operation, size: .medium, sidebar: Layout.sidebarDefaultWidth
        )
        #expect(probe.fit?.showsPill == true, "\(kind) \(operation): \(String(describing: probe.fit))")
    }

    @Test(arguments: sizes, [Layout.sidebarDefaultWidth, Layout.sidebarMinWidth])
    func theHashIsNeverCut(size: UITextSize, sidebar: Double) async throws {
        for operation in [GitOperation.none, .merging, .rebasing] {
            let probe = try await measure(Self.detached, operation: operation, size: size, sidebar: sidebar)
            let detail = "\(operation) \(size) \(sidebar): \(String(describing: probe.fit)) \(probe.titleWidth)"
            let least = probe.fit?.showsPhrase == true ? "Detached at \(Self.hash)" : Self.hash
            #expect(probe.titleWidth >= width(of: least, at: size) - 1, "\(detail)")
        }
    }

    @Test(arguments: sizes, [Layout.sidebarDefaultWidth, Layout.sidebarMinWidth])
    func theNameGoesBelowItsFloorOnlyWithThePillGone(size: UITextSize, sidebar: Double) async throws {
        let probe = try await measure(Self.feature, operation: .merging, size: size, sidebar: sidebar)
        let floor = BranchLineTitle(name: "feature/project-rail").nameFloor
        let detail = "\(size) \(sidebar): \(String(describing: probe.fit)) \(probe.titleWidth)"
        if probe.fit == .truncatedCompact {
            let compact = BranchLineTitle(name: "feature/project-rail").compactNameFloor
            #expect(probe.titleWidth >= width(of: compact, at: size) - 1, "\(detail)")
        } else if probe.fit?.showsPill == true || probe.fit?.keepsNameFloor == true {
            #expect(probe.titleWidth >= width(of: floor, at: size) - 1, "\(detail)")
        } else {
            #expect(probe.fit == .belowFloor, "\(detail)")
            #expect(probe.fit?.showsPill == false, "\(detail)")
        }
    }

    /// Nothing is given up unconditionally: with the room, each phrase and pill comes back.
    @Test(arguments: sizes)
    func withRoomNothingIsGivenUp(size: UITextSize) async throws {
        let rebasing = try await measure(Self.detached, operation: .rebasing, size: .medium, sidebar: Self.wide)
        #expect(rebasing.fit == .full, "\(String(describing: rebasing.fit))")
        let unborn = try await measure(Self.unborn, operation: .none, size: size, sidebar: Self.wide)
        #expect(unborn.fit == .full, "\(size): \(String(describing: unborn.fit))")
        #expect(unborn.titleWidth >= width(of: "main — No commits yet", at: size) - 1)
    }

    @Test func aShortNameKeepsEverything() async throws {
        let main = GitHead.branch(name: "main", oid: "1a2b3c4d5e6f")
        let probe = try await measure(main, operation: .none, size: .extraLarge, sidebar: Layout.sidebarMinWidth)
        #expect(probe.fit == .full, "\(String(describing: probe.fit)) \(probe.titleWidth)")
    }

    /// The pill stays at Extra Large at the scaled default and minimum sidebar width in the real merge state (brief 30
    /// G3); the compact floor is what keeps it at the minimum.
    @Test(arguments: [GitOperation.merging, .rebasing], [Self.extraLargeDefault, Self.extraLargeMinimum])
    func thePillStaysAtTheScaledWidths(operation: GitOperation, sidebar: Double) async throws {
        let probe = try await measure(Self.feature, operation: operation, size: .extraLarge, sidebar: sidebar)
        #expect(probe.fit?.showsPill == true, "\(operation) \(sidebar): \(String(describing: probe.fit))")
    }

    /// The Vietnamese pill text ("Đang merge", wider than "Merging") also leaves the compact floor room at the
    /// narrowest Extra Large sidebar: the slot measured in English, minus the extra pill width.
    @Test func theCompactFloorFitsTheVietnamesePill() async throws {
        let probe = try await measure(
            Self.feature, operation: .rebasing, size: .extraLarge, sidebar: Self.extraLargeMinimum
        )
        let font = NSFont.systemFont(
            ofSize: UITextSize.extraLarge.scale.textSize(Typography.branchOperationPill.size), weight: .semibold
        )
        let bundle = try LocalizationBundle.bundle(for: "vi")
        let english = ("Rebasing" as NSString).size(withAttributes: [.font: font]).width
        let vietnamese = (bundle.localizedString(forKey: "git.operation.rebasing", value: nil, table: "Workspace")
            as NSString).size(withAttributes: [.font: font]).width
        let slot = probe.titleWidth - max(0, vietnamese - english)
        let floor = width(of: BranchLineTitle(name: "feature/project-rail").compactNameFloor, at: .extraLarge)
        #expect(slot >= floor, "slot \(slot), floor \(floor)")
    }

    @Test func whatIsHiddenStaysInTheLabel() throws {
        let presentation = BranchSnapshotWindow.status(head: Self.feature, operation: .merging)
        let state = GitPanelState.ready(GitStatusPresentation(status: presentation))
        let line = try #require(SidebarBranchLine(state: state))
        #expect(line.accessibilityLabel.contains("feature/project-rail"))
        #expect(line.accessibilityLabel.contains("2"))
        #expect(line.accessibilityLabel.contains(line.operation ?? "missing"))
    }

    @Test func eachHeadHasItsOwnSteps() throws {
        func line(_ head: GitHead) throws -> SidebarBranchLine {
            let status = BranchSnapshotWindow.status(head: head)
            return try #require(SidebarBranchLine(state: .ready(GitStatusPresentation(status: status))))
        }
        #expect(try line(Self.feature).fits == BranchLineFit.branchSteps)
        #expect(try line(Self.detached).fits == BranchLineFit.detachedSteps)
        #expect(try line(Self.unborn).fits == BranchLineFit.unbornSteps)
        #expect(try line(Self.detached).titleParts == BranchLineTitle(hash: Self.hash))
        #expect(try line(Self.unborn).titleParts == BranchLineTitle(name: "main"))
    }

    @Test func theFloorIsTheFirstCharactersOrTheWholeName() {
        #expect(Limits.branchNameMinimumCharacters == 14)
        #expect(BranchLineTitle(name: "feature/project-rail").nameFloor == "feature/projec")
        #expect(BranchLineTitle(name: "main").nameFloor == "main")
    }

    @Test func aHashCannotTruncateAndABranchNameCan() {
        #expect(!BranchLineTitle(hash: Self.hash).mayTruncate)
        #expect(BranchLineTitle(name: "main").mayTruncate)
    }

    @Test func whatEachStepShows() {
        #expect(BranchLineFit.branchSteps.filter(\.showsCounts) == [.full])
        #expect(BranchLineFit.branchSteps.filter { !$0.showsPill } == [.withoutPill, .belowFloor])
        #expect(BranchLineFit.detachedSteps.filter(\.showsPill) == [.full, .withoutPhrase])
        #expect(BranchLineFit.detachedSteps.filter(\.showsPhrase) == [.full])
        #expect(BranchLineFit.detachedSteps.allSatisfy { $0 != .belowFloor })
        #expect(BranchLineFit.unbornSteps.filter(\.showsPhrase) == [.full, .withoutCounts])
        #expect(BranchLineFit.branchSteps.filter(\.keepsNameFloor) == [.truncated, .truncatedCompact, .withoutPill])
    }
}
