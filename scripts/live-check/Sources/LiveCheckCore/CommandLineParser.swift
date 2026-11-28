import Foundation

/// Parses `kite-live-check <subcommand> [--option value]...` (arguments without the program name).
public struct CommandLineParser: Sendable {
    public let catalog: CheckCatalog

    public init(catalog: CheckCatalog) {
        self.catalog = catalog
    }

    public func parse(_ arguments: [String]) throws -> ParsedCommand {
        guard let first = arguments.first else { throw UsageError.missingSubcommand }
        if ["--help", "-h"].contains(first) {
            return ParsedCommand(subcommand: .help)
        }
        guard let subcommand = Subcommand(rawValue: first) else { throw UsageError.unknownSubcommand(first) }
        let rest = Array(arguments.dropFirst())
        if rest.contains("--help") || rest.contains("-h") {
            return ParsedCommand(subcommand: .help)
        }
        let all = try optionValues(rest, for: subcommand)
        for required in subcommand.requiredOptions where all[required] == nil {
            throw UsageError.missingOption(required, subcommand)
        }
        let values = all.compactMapValues(\.last)
        return try ParsedCommand(
            subcommand: subcommand,
            app: values["--app"],
            root: values["--root"],
            lockOwner: values["--lock-owner"],
            checks: values["--checks"].map(checkIDs),
            evidence: values["--evidence"],
            round: values["--round"].map(EvidenceRound.validated) ?? EvidenceRound.current,
            appearance: appearance(values["--appearance"]),
            engine: values["--engine"].map(TerminalEngine.parse),
            mode: values[RunMode.option].map(RunMode.parse) ?? .focusSafe,
            owner: values["--owner"],
            opens: (all["--open"] ?? []).map(FixturePathPolicy.relativePath),
            defaults: (all["--default"] ?? []).map(DefaultsEntry.parse),
            out: values["--out"],
            launches: values["--launches"].map(launchCount) ?? Limits.axSmokeLaunches
        )
    }

    /// Every option's values in order; only `Subcommand.repeatableOptions` may have more than one.
    private func optionValues(_ arguments: [String], for subcommand: Subcommand) throws -> [String: [String]] {
        var values: [String: [String]] = [:]
        var index = 0
        while index < arguments.count {
            let option = arguments[index]
            guard subcommand.allowedOptions.contains(option) else {
                throw UsageError.unknownOption(option, subcommand)
            }
            guard index + 1 < arguments.count, !arguments[index + 1].hasPrefix("--") else {
                throw UsageError.missingValue(option)
            }
            guard values[option] == nil || subcommand.repeatableOptions.contains(option) else {
                throw UsageError.repeatedOption(option)
            }
            values[option, default: []].append(arguments[index + 1])
            index += 2
        }
        return values
    }

    private func checkIDs(_ list: String) throws -> [String] {
        let named = list.split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
        let ids = CheckCatalog.expandingGroups(named)
        guard !ids.isEmpty else { throw UsageError.emptyChecks }
        let unknown = catalog.selection(ids).unknown
        guard unknown.isEmpty else { throw UsageError.unknownChecks(unknown) }
        return ids
    }

    private func launchCount(_ value: String) throws -> Int {
        guard let count = Int(value), (1 ... Limits.axSmokeMaxLaunches).contains(count) else {
            throw UsageError.badLaunchCount(value)
        }
        return count
    }

    private func appearance(_ value: String?) throws -> Appearance {
        guard let value else { return .light }
        guard let appearance = Appearance(rawValue: value) else { throw UsageError.badAppearance(value) }
        return appearance
    }
}
