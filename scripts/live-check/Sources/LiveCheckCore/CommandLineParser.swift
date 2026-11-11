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
        let values = try optionValues(rest, for: subcommand)
        for required in subcommand.requiredOptions where values[required] == nil {
            throw UsageError.missingOption(required, subcommand)
        }
        return try ParsedCommand(
            subcommand: subcommand,
            app: values["--app"],
            root: values["--root"],
            lockOwner: values["--lock-owner"],
            checks: values["--checks"].map(checkIDs),
            evidence: values["--evidence"],
            appearance: appearance(values["--appearance"])
        )
    }

    private func optionValues(_ arguments: [String], for subcommand: Subcommand) throws -> [String: String] {
        var values: [String: String] = [:]
        var index = 0
        while index < arguments.count {
            let option = arguments[index]
            guard subcommand.allowedOptions.contains(option) else {
                throw UsageError.unknownOption(option, subcommand)
            }
            guard index + 1 < arguments.count, !arguments[index + 1].hasPrefix("--") else {
                throw UsageError.missingValue(option)
            }
            guard values[option] == nil else { throw UsageError.repeatedOption(option) }
            values[option] = arguments[index + 1]
            index += 2
        }
        return values
    }

    private func checkIDs(_ list: String) throws -> [String] {
        let ids = list.split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
        guard !ids.isEmpty else { throw UsageError.emptyChecks }
        let unknown = catalog.selection(ids).unknown
        guard unknown.isEmpty else { throw UsageError.unknownChecks(unknown) }
        return ids
    }

    private func appearance(_ value: String?) throws -> Appearance {
        guard let value else { return .light }
        guard let appearance = Appearance(rawValue: value) else { throw UsageError.badAppearance(value) }
        return appearance
    }
}
