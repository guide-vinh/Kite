import Foundation

/// The grep-able `KITE-AGENT` lines of the agent fixture suite (step 50 X1b): metric names, engine and fixture
/// names, font names and numbers only, never terminal content (CLAUDE.md §6).
enum AgentReport {
    static let prefix = "KITE-AGENT"
    private static let decimals = 3

    static func line(_ metric: String, _ labels: [String: String], _ values: [String: Double] = [:]) {
        let labelText = labels.sorted { $0.key < $1.key }.map { "\($0.key)=\($0.value)" }
        let valueText = values.sorted { $0.key < $1.key }.map { "\($0.key)=\(format($0.value))" }
        print(([prefix, metric] + labelText + valueText).joined(separator: " "))
    }

    static func format(_ value: Double) -> String {
        value.rounded() == value ? String(Int(value)) : String(format: "%.\(decimals)f", value)
    }
}
