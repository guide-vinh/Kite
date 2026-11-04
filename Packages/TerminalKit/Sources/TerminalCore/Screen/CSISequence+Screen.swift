import Foundation

/// Parameter access for the screen model (ECMA-48 §5.4.2: an empty or 0 count or position means 1).
extension CSISequence {
    /// The value of parameter `index`, `nil` when missing or empty.
    func value(at index: Int) -> Int? {
        index < parameters.count ? parameters[index].value : nil
    }

    /// Parameter `index` as a count or 1-based position: missing, empty or 0 gives 1.
    func count(at index: Int) -> Int {
        max(value(at: index) ?? 1, 1)
    }

    /// The value of the first parameter, 0 when missing (ED, EL).
    var selector: Int {
        value(at: 0) ?? 0
    }
}
