import TerminalCore

/// Splits an SGR parameter list into its selectors for the sequence inventory, dropping colour arguments:
/// `38;5;196` → `38;5`, `48;2;1;2;3` → `48;2`, `38:2::1:2:3` → `38:2`, `4:3` → `4:3`, an empty parameter → `0`.
enum SGRSelectors {
    /// Selectors that take a colour: 38 (foreground), 48 (background), 58 (underline colour).
    private static let extendedColourSelectors: Set<Int> = [38, 48, 58]
    /// Colour-space argument → number of parameters it consumes after the selector (including itself).
    private static let extendedColourLengths = [5: 2, 2: 4]
    /// Plain colour selectors: 30–37, 40–47, 90–97, 100–107.
    private static let plainColourRanges = [30 ... 37, 40 ... 47, 90 ... 97, 100 ... 107]

    static func selectors(of parameters: [CSIParameter]) -> [String] {
        var selectors: [String] = []
        var index = 0
        while index < parameters.count {
            let parameter = parameters[index]
            let value = parameter.value ?? 0
            if let firstSub = parameter.subParameters.first {
                selectors.append("\(value):\(firstSub.map(String.init) ?? "")")
                index += 1
            } else if extendedColourSelectors.contains(value), index + 1 < parameters.count,
                      let space = parameters[index + 1].value, let length = extendedColourLengths[space]
            {
                selectors.append("\(value);\(space)")
                index += 1 + length
            } else {
                selectors.append(String(value))
                index += 1
            }
        }
        return selectors
    }

    /// True when the selector text sets a colour (plain or extended), e.g. `31`, `38;5`, `48:2`.
    static func isColour(_ selector: String) -> Bool {
        let leading = selector.prefix { $0.isNumber }
        guard let value = Int(leading) else {
            return false
        }
        return extendedColourSelectors.contains(value) || plainColourRanges.contains { $0.contains(value) }
    }
}
