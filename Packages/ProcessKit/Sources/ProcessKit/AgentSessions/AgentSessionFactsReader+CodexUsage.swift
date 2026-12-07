import CoreKit
import Foundation

/// Codex's account usage: the newest `rate_limits` among the newest rollouts of the last days. Not every rollout has
/// one, so the files are read newest first until no older file can hold a newer report.
extension AgentSessionFactsReader {
    func codexUsage(now: Date) async -> AccountUsage {
        let codexHome = await configDirectories().codex
        var usage = AccountUsage()
        for (file, modified) in newestRollouts(codexHome: codexHome, now: now) {
            if let fiveHours = usage.fiveHours, let week = usage.week, min(fiveHours.seenAt, week.seenAt) > modified {
                break
            }
            if let found = rolloutUsage(file) {
                usage = usage.merged(with: found)
            }
        }
        return usage
    }

    /// The account usage a rollout's lines report, the last report of each window.
    static func usage(in lines: [CodexRolloutLine]) -> AccountUsage {
        var usage = AccountUsage()
        for line in lines where line.payload?.type == CodexRolloutLine.tokenCountEvent {
            guard let seenAt = line.timestamp?.date, let limits = line.payload?.rateLimits else {
                continue
            }
            for window in limits.windows {
                if window.isFiveHours {
                    usage.fiveHours = window.window(seenAt: seenAt) ?? usage.fiveHours
                } else if window.isWeek {
                    usage.week = window.window(seenAt: seenAt) ?? usage.week
                }
            }
        }
        return usage
    }

    private func newestRollouts(codexHome: URL, now: Date) -> [(file: URL, modified: Date)] {
        let days = CodexDayFolders.folders(
            codexHome: codexHome, endingAt: now, count: ProcessKitLimits.codexUsageDayFolders, calendar: calendar
        )
        var files: [(file: URL, modified: Date)] = []
        for file in days.flatMap(rollouts) {
            do throws(AgentSessionFactsError) {
                try files.append((file, fileReader.stamp(of: file).modified))
            } catch {
                log.record(.failed(.codexUsage, error))
            }
        }
        return Array(files.sorted { $0.modified > $1.modified }.prefix(ProcessKitLimits.codexUsageRollouts))
    }

    private func rolloutUsage(_ file: URL) -> AccountUsage? {
        let reader = JSONLinesTailReader(fileReader: fileReader, maxBytes: ProcessKitLimits.codexUsageMaxTailBytes)
        return cached(&rolloutUsages, file: file, stage: .codexUsage) { () throws(AgentSessionFactsError) in
            let result = try reader.read(file, as: CodexRolloutLine.self) { !Self.usage(in: $0).isEmpty }
            log.record(.tailRead(
                .codexUsage, decoded: result.decoding.entries.count, skipped: result.decoding.skipped,
                bytes: result.bytesRead
            ))
            return Self.usage(in: result.decoding.entries)
        }
    }
}
