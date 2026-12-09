/// The rules of `git check-ref-format --branch`, in pure Swift so no process runs per keystroke, plus the checks
/// against the branches already loaded (git spec §2). Git stays the authority: `createBranch` errors still show.
/// `BranchNameValidatorAgreementTests` runs real git on the same names.
enum BranchNameValidator {
    private static let separator: Character = "/"
    private static let lockSuffix = ".lock"
    private static let forbiddenSequences = ["..", "@{", "//"]
    private static let forbiddenCharacters = Set("~^:?*[\\ ")
    /// Below this is an ASCII control character.
    private static let firstPrintableScalar: UInt32 = 0x20
    private static let deleteScalar: UInt32 = 0x7F
    /// `git switch` reads these as HEAD or an option, and `check-ref-format --branch` refuses `HEAD` and a leading `-`.
    private static let headName = "HEAD"
    private static let headShorthand = "@"
    private static let optionPrefix = "-"

    /// What is wrong with `name` as a new branch among `existing`, or `nil` when it can be created. `name` is not
    /// empty.
    static func problem(with name: String, existing: [String]) -> BranchNameProblem? {
        if name.hasPrefix(String(separator)) || name.hasSuffix(String(separator)) {
            return .slash
        }
        guard isValidFormat(name) else {
            return .invalid
        }
        if existing.contains(name) {
            return .exists(name: name)
        }
        return refInTheWay(of: name, existing: existing).map { .refDirectory(name: name, ref: $0) }
    }

    private static func isValidFormat(_ name: String) -> Bool {
        guard !name.isEmpty, name != headName, name != headShorthand, !name.hasPrefix(optionPrefix),
              !name.hasSuffix("."),
              !forbiddenSequences.contains(where: name.contains),
              !name.contains(where: forbiddenCharacters.contains),
              !name.unicodeScalars.contains(where: isControl)
        else {
            return false
        }
        return name.split(separator: separator, omittingEmptySubsequences: false).allSatisfy(isValidComponent)
    }

    private static func isValidComponent(_ component: Substring) -> Bool {
        !component.hasPrefix(".") && !component.hasSuffix(lockSuffix)
    }

    private static func isControl(_ scalar: Unicode.Scalar) -> Bool {
        scalar.value < firstPrintableScalar || scalar.value == deleteScalar
    }

    /// The branch that makes `name` impossible: one inside the folder `name` would be, or one that is a folder of it.
    private static func refInTheWay(of name: String, existing: [String]) -> String? {
        let folder = name + String(separator)
        return existing.first { $0.hasPrefix(folder) || name.hasPrefix($0 + String(separator)) }
    }
}
