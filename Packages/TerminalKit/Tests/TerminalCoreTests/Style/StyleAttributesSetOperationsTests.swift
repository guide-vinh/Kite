import TerminalCore
import Testing

/// Brief KX-06: `TerminalStyleAttributes`' concrete set operations give what the standard library's `OptionSet`
/// defaults give, for every pair of the 256 attribute values. `Reference` is a plain `OptionSet` with the defaults.
struct StyleAttributesSetOperationsTests {
    private struct Reference: OptionSet {
        let rawValue: UInt8
    }

    private static let values = (0 ... UInt8.max).map(\.self)

    @Test func queriesMatchTheOptionSetDefaults() {
        var mismatches: [String] = []
        func check(_ equal: Bool, _ line: Int = #line) {
            if !equal {
                mismatches.append("line \(line)")
            }
        }
        for left in Self.values {
            let own = TerminalStyleAttributes(rawValue: left), reference = Reference(rawValue: left)
            check(own.isEmpty == reference.isEmpty)
            for right in Self.values {
                let ownOther = TerminalStyleAttributes(rawValue: right), referenceOther = Reference(rawValue: right)
                check(own.contains(ownOther) == reference.contains(referenceOther))
                check(own.isDisjoint(with: ownOther) == reference.isDisjoint(with: referenceOther))
                check(own.isSubset(of: ownOther) == reference.isSubset(of: referenceOther))
                check(own.isSuperset(of: ownOther) == reference.isSuperset(of: referenceOther))
                check(own.union(ownOther).rawValue == reference.union(referenceOther).rawValue)
                check(own.intersection(ownOther).rawValue == reference.intersection(referenceOther).rawValue)
                check(
                    own.symmetricDifference(ownOther).rawValue
                        == reference.symmetricDifference(referenceOther).rawValue
                )
                check(own.subtracting(ownOther).rawValue == reference.subtracting(referenceOther).rawValue)
            }
        }
        #expect(mismatches.isEmpty, "\(mismatches.prefix(10))")
    }

    @Test func mutationsMatchTheOptionSetDefaults() {
        var mismatches: [String] = []
        func check(_ equal: Bool, _ line: Int = #line) {
            if !equal {
                mismatches.append("line \(line)")
            }
        }
        for left in Self.values {
            for right in Self.values {
                var own = TerminalStyleAttributes(rawValue: left), reference = Reference(rawValue: left)
                let ownOther = TerminalStyleAttributes(rawValue: right), referenceOther = Reference(rawValue: right)
                let inserted = own.insert(ownOther), referenceInserted = reference.insert(referenceOther)
                check(inserted.inserted == referenceInserted.inserted)
                check(inserted.memberAfterInsert.rawValue == referenceInserted.memberAfterInsert.rawValue)
                check(own.rawValue == reference.rawValue)

                own = TerminalStyleAttributes(rawValue: left)
                reference = Reference(rawValue: left)
                check(own.remove(ownOther)?.rawValue == reference.remove(referenceOther)?.rawValue)
                check(own.rawValue == reference.rawValue)

                own = TerminalStyleAttributes(rawValue: left)
                reference = Reference(rawValue: left)
                check(own.update(with: ownOther)?.rawValue == reference.update(with: referenceOther)?.rawValue)
                check(own.rawValue == reference.rawValue)
            }
        }
        #expect(mismatches.isEmpty, "\(mismatches.prefix(10))")
    }

    @Test func literalsAndTheEmptySetMatchTheOptionSetDefaults() {
        let own: TerminalStyleAttributes = [.bold, .italic, .overline, .bold]
        let reference: Reference = [
            Reference(rawValue: 1 << 0),
            Reference(rawValue: 1 << 2),
            Reference(rawValue: 1 << 7),
        ]
        #expect(own.rawValue == reference.rawValue)
        #expect(TerminalStyleAttributes().rawValue == Reference().rawValue)
        let empty: TerminalStyleAttributes = []
        #expect(empty.isEmpty)
    }
}
