import CoreKit
import Foundation

/// AUTORESUME: the AI sessions that ran when Kite relaunched into an update start again on their own, and Resume All
/// takes every Resume offer of the panel at once (normal relaunches).
///
/// After the restore (`+Restore`), the panel takes its project's tabs from the update marker (`UpdateRelaunchResumes`,
/// once per app run). With Settings → General → AI agents → "Resume agent sessions after an update" on, each of those
/// tabs whose Resume offer still names the same agent gets its offer's line typed (`typeResumeLine`, the offer bar's
/// path: the tool check, the session baseline, the shell idle), one tab after the other in strip order,
/// `Timing.updateResumeStagger` apart after `Timing.updateResumeFirstDelay`. A tab is typed into only once its shell is
/// at its prompt (`isReadyForUpdateResume`, then `typeAgentLine`'s idle probe); it is checked again
/// `Timing.updateResumeRetryInterval` later, at most `Limits.updateResumeReadinessChecks` times, and then keeps its
/// offer. A tab that ran no agent, or whose offer was dismissed, resumed or ended meanwhile, is never typed into. With
/// the setting off, the tabs only offer Resume (G4).
extension TerminalTabsViewModel {
    /// Whether Resume All is enabled: some tab of the panel shows a Resume offer.
    var canResumeAll: Bool {
        tabs.contains { resumeOffer(ofTab: $0.id) != nil }
    }

    /// Resume All: types each offered session's line, tab after tab in strip order (the offer bar's Resume for each).
    func resumeAll() async {
        for tab in tabs where resumeOffer(ofTab: tab.id) != nil {
            guard !isClosed, let offer = resumeOffer(ofTab: tab.id) else {
                continue
            }
            await typeResumeLine(await resumeLine(of: offer), in: tab)
        }
    }

    /// Starts the update resume of `restored` (this project's remembered tabs, in record order) when the update marker
    /// names some of them; returns the running resume (tests await it), `nil` when there is nothing to resume.
    @discardableResult
    func startUpdateResumes(restored: [TerminalTab]) -> Task<Void, Never>? {
        guard let memory, let resumes = memory.updateResumes else {
            return nil
        }
        let entries = resumes.take(project: projectRoot)
        guard !entries.isEmpty, memory.store.value(for: AppSettings.resumesAgentsAfterUpdate) else {
            return nil
        }
        let targets = Self.updateResumeTargets(entries, restored: restored)
        guard !targets.isEmpty else {
            return nil
        }
        logger.info("Resuming \(targets.count, privacy: .public) AI sessions after an update")
        return Task { [weak self] in
            await self?.runUpdateResumes(targets, resumes: resumes)
        }
    }

    /// The restored tabs the marker's `entries` name, in strip order: each at its index, with a Resume offer for the
    /// same agent kind. A tab that ran no agent is never one of them.
    static func updateResumeTargets(
        _ entries: [UpdateRelaunchMarker.Entry], restored: [TerminalTab]
    ) -> [TerminalTab] {
        entries.map(\.tabIndex).sorted().compactMap { index -> TerminalTab? in
            guard restored.indices.contains(index), let offer = restored[index].resumeOffer,
                  entries.contains(where: { $0.tabIndex == index && $0.agentKind == offer.kind.rawValue })
            else {
                return nil
            }
            return restored[index]
        }
    }

    /// Whether a shell is at its prompt for the update resume: it runs, it printed something, its shell integration
    /// (when on) saw the first prompt mark, and it is not at a secret prompt.
    static func isReadyForUpdateResume(
        isRunning: Bool, hasOutput: Bool, integration: ShellIntegrationStatus, isAtSecretPrompt: Bool
    ) -> Bool {
        isRunning && hasOutput && integration != .waiting && !isAtSecretPrompt
    }

    // MARK: Private

    private func runUpdateResumes(_ targets: [TerminalTab], resumes: UpdateRelaunchResumes) async {
        for (order, tab) in targets.enumerated() {
            let delay = order == 0 ? resumes.pacing.firstDelay : resumes.pacing.stagger
            guard await resumes.sleep(delay), !isClosed else {
                return
            }
            await resumeWhenReady(tab, resumes: resumes)
        }
    }

    /// Types `tab`'s offer once its shell is ready; gives up when the offer goes, the tab closes, the tool is not
    /// found, or the shell is not ready after the last check.
    private func resumeWhenReady(_ tab: TerminalTab, resumes: UpdateRelaunchResumes) async {
        for check in 0 ..< resumes.pacing.readinessChecks {
            if check > 0 {
                guard await resumes.sleep(resumes.pacing.retryInterval), !isClosed else {
                    return
                }
            }
            guard tabs.contains(where: { $0.id == tab.id }), let offer = tab.resumeOffer,
                  agentKind(ofTab: tab.id) == nil
            else {
                return // Closed, resumed, dismissed, or an agent runs there now.
            }
            guard isReadyForUpdateResume(tab) else {
                continue
            }
            switch await typeResumeLine(await resumeLine(of: offer), in: tab, reportsBusy: false) {
            case .typed, .toolNotFound:
                return
            case .busy, .unavailable:
                continue
            }
        }
        logger.info("A tab's shell was not ready; its AI session keeps the Resume offer")
    }

    private func isReadyForUpdateResume(_ tab: TerminalTab) -> Bool {
        Self.isReadyForUpdateResume(
            isRunning: tab.isRunning, hasOutput: tab.lastOutputAt != nil,
            integration: tab.shellIntegrationStatus, isAtSecretPrompt: tab.session?.isAtSecretPrompt ?? false
        )
    }
}
