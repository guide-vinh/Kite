import ApplicationServices
import Foundation
import LiveCheckCore

/// 43.7: a fixture project `t43-watch/Kite` (one file) is made unwatchable by `chmod 000` on the folder itself, then
/// opened with the copy (by path). Its permissions are put back right after the banner wait, and always in cleanup.
/// If the watcher banner shows ("Changes in “…” can’t be watched."): its AX text, word joiners removed, is exactly
/// that with the path "~/…/Kite" (no trailing slash), and the joiners glue the whole path (`T43Banner`); then a file
/// is made, Retry pressed (AXPress): the banner goes and the file's row shows in the tree. If chmod does not provoke
/// the banner, the check says what it saw and leaves the provoking part (and with it path, wrap and Retry) to a
/// person. The wrap itself is the catalog's manual part.
struct T43WatchBannerCheck: Check {
    let id = "43.7"

    func run(_ context: CheckContext) async throws -> CheckOutcome {
        let t43 = T43Driver(context: context)
        let relative = "\(T43Labels.watchRoot)/\(T43Labels.watchProject)"
        let project = context.fixture(relative)
        return try await t43.terminal.session(cleanup: {
            setPermissions(project, Self.readable, context)
            await t43.finishClean()
            t43.removeFixture(T43Labels.watchRoot)
        }, { verdict in
            let folder = try t43.makeFolder(relative)
            try Data(FixtureContents.notesText.utf8).write(to: folder.appendingPathComponent(FixtureContents.notesFile))
            setPermissions(project, Self.unreadable, context)
            do {
                try await context.openWithCopy([project])
            } catch {
                setPermissions(project, Self.readable, context)
                verdict.person("the watcher banner: the copy could not open the unreadable folder "
                    +
                    "(\(error.localizedDescription)); a person makes a folder unwatchable and checks path, wrap, Retry")
                return
            }
            var banner: AXElement?
            _ = try await Waiter.until(timeout: Timing.t43BannerWait) {
                banner = watchBanner(context)
                return banner != nil
            }
            setPermissions(project, Self.readable, context)
            guard let banner, let text = banner.valueText ?? banner.title ?? banner.label else {
                verdict.person("the watcher banner: chmod 000 on the project folder did not provoke it (texts seen: "
                    + "\(seenTexts(context))); a person makes a folder unwatchable and checks path, wrap and Retry")
                return
            }
            judge(text, project: project, &verdict)
            _ = await context.screenshot()
            try await retry(t43, project: project, &verdict)
        })
    }

    private static let unreadable: Int16 = 0
    private static let readable: Int16 = 0o755

    @MainActor
    private func setPermissions(_ url: URL, _ mode: Int16, _ context: CheckContext) {
        guard FileManager.default.fileExists(atPath: url.path) else { return }
        do {
            try FileManager.default.setAttributes([.posixPermissions: NSNumber(value: mode)], ofItemAtPath: url.path)
        } catch {
            context.log("chmod \(String(mode, radix: 8)) \(url.lastPathComponent): \(error.localizedDescription)")
        }
    }

    /// The static text of any window of the copy whose text (joiners removed) ends like the watcher message.
    @MainActor
    private func watchBanner(_ context: CheckContext) -> AXElement? {
        for window in context.app.windows {
            let banner = AXSearch.all(AXQuery(role: kAXStaticTextRole), under: window).first { element in
                let text = element.valueText ?? element.title ?? element.label ?? ""
                return T43Banner.unglued(text).hasSuffix(T43Labels.watchFailedEnd)
            }
            if let banner {
                return banner
            }
        }
        return nil
    }

    /// A file tree row of any window that names `file`.
    @MainActor
    private func treeShows(_ file: String, _ context: CheckContext) -> Bool {
        context.app.windows.contains { window in
            AXSearch.all(AXQuery(role: kAXRowRole), under: window).contains { row in
                AXSearch.first(AXQuery(value: file), under: row) != nil
                    || AXSearch.first(AXQuery(label: file), under: row) != nil
            }
        }
    }

    @MainActor
    private func seenTexts(_ context: CheckContext) -> String {
        let windows = context.app.windows.filter { ProjectWindowTitle.shows($0.title, project: T43Labels.watchProject) }
        let texts = windows.flatMap { TerminalAX.texts(under: $0) }.map(T43Banner.unglued)
        let long = texts.filter { $0.count > Limits.t43ShortTextLength }.prefix(Limits.t43SeenTexts)
        return long.isEmpty ? "no project window or no message" : long.joined(separator: " | ")
    }

    private func judge(_ text: String, project: URL, _ verdict: inout TerminalVerdict) {
        let path = T43Banner.displayPath(project, home: FileManager.default.homeDirectoryForCurrentUser)
        let issues = T43Banner.issues(text, expectedPath: path)
        verdict.require(
            issues.isEmpty,
            "the banner reads \(T43Labels.watchFailed(path: path))",
            seen: issues.isEmpty ? "exactly that" : issues.joined(separator: "; ")
        )
        verdict.note(T43Banner.isGlued(text, path: path) ? "the AX text carries the word joiners around the path"
            : "the AX text carries no word joiners (wrapping judged on the screenshot only)")
    }

    @MainActor
    private func retry(_ t43: T43Driver, project: URL, _ verdict: inout TerminalVerdict) async throws {
        let context = t43.context
        try Data(FixtureContents.notesText.utf8).write(to: project.appendingPathComponent(T43Labels.createdMeanwhile))
        guard let button = TerminalAX.anywhere(AXQuery(role: kAXButtonRole, title: T43Labels.retry), in: context.app)
            ?? TerminalAX.anywhere(AXQuery(role: kAXButtonRole, label: T43Labels.retry), in: context.app)
        else {
            verdict.require(false, "the banner's Retry button", seen: "none")
            return
        }
        try context.gate.press(button)
        let gone = try await Waiter.until(timeout: Timing.t43RetryWait) { watchBanner(context) == nil }
        verdict.require(gone, "Retry clears the banner", seen: gone ? "banner gone" : "banner still shows")
        let row = try await Waiter.until(timeout: Timing.t43RetryWait) {
            treeShows(T43Labels.createdMeanwhile, context)
        }
        verdict.require(
            row,
            "the file made meanwhile shows in the tree",
            seen: row ? T43Labels.createdMeanwhile : "no row"
        )
    }
}
