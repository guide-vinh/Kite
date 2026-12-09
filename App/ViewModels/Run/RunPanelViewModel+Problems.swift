import CoreKit
import Foundation

/// The Problems list of the latest run (step 47, FR-RUN-07/08): the run's output parsed off the main actor, the paths
/// resolved against the disk off it too, and a click or Return on a resolved row opening the file at its line and
/// column. Without shell integration, Read Output parses the run tab's scrollback on request.
extension RunPanelViewModel {
    /// Read Output (no shell integration): parses the newest `Limits.problemScanLines` lines of the run tab's output.
    /// Returns once the list is shown (tests await it); nothing when the tab is gone.
    func readOutput() async {
        guard var record = latestRun, let session = liveTab(id: record.tabID)?.session else { return }
        let runID = record.id
        record.isReadingOutput = true
        latestRun = record
        let output = await session.scrollbackText(maxLines: Limits.problemScanLines, maxBytes: Limits.problemScanBytes)
        guard var current = latestRun, current.id == runID else { return }
        if current.state.isRunning {
            current.state = .readFromOutput
            trackers[runID] = nil // The list now comes from the output read; a late end does not replace it.
        }
        latestRun = current
        parse(output, for: runID)
        await parseTask?.value
    }

    /// Parses `output` into the latest run's problems (when `runID` is still the latest run).
    func parse(_ output: String, for runID: UUID) {
        if var record = latestRun, record.id == runID {
            record.isReadingOutput = true
            latestRun = record
        }
        let services = services
        let root = projectRoot
        let folder = latestRun?.folder ?? root
        parseTask = Task { [weak self] in
            let report = await Self.report(for: output, parser: services.parser)
            let locations = await services.locations.locations(
                for: report.problems, runFolder: folder, projectRoot: root
            )
            guard let self, var record = latestRun, record.id == runID else { return }
            record.problems = RunProblemList(report: report, locations: locations)
            record.isReadingOutput = false
            latestRun = record
        }
    }

    /// A click or Return on a problem row: opens its file at its line and column; an unresolved row does nothing.
    func open(_ row: RunProblemRow) {
        guard let url = row.location.url else { return }
        openLocation(url, row.problem.line, row.openColumn)
    }

    /// Return or a double click on the selected row: runs a task, opens a problem.
    func activate(_ id: RunRowID) {
        switch id {
        case let .task(taskID):
            guard canRun, let task = detection?.tasks.first(where: { $0.id == taskID }) else { return }
            run(task)
        case let .problem(index):
            guard let row = latestRun?.problems?.rows.first(where: { $0.id == index }) else { return }
            open(row)
        }
    }

    @concurrent
    private nonisolated static func report(for output: String, parser: any BuildProblemParsing) async
        -> BuildProblemReport
    {
        parser.report(for: output)
    }
}
