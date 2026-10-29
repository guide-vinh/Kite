/// Named constants of the `git status --porcelain=v2 -z --branch` format (see `git help status`).
enum PorcelainV2 {
    /// Terminates every entry (header or record) with `-z`.
    static let entryTerminator = UInt8(ascii: "\0")
    /// Separates fields inside one entry.
    static let fieldSeparator = UInt8(ascii: " ")

    // Record type prefixes (first byte of an entry).
    static let headerPrefix = UInt8(ascii: "#")
    static let ordinaryPrefix = UInt8(ascii: "1")
    static let renamedOrCopiedPrefix = UInt8(ascii: "2")
    static let unmergedPrefix = UInt8(ascii: "u")
    static let untrackedPrefix = UInt8(ascii: "?")
    static let ignoredPrefix = UInt8(ascii: "!")

    /// Bytes taken by the record type and the separator that follows it.
    static let prefixLength = 2

    // Field counts below include the record type and the trailing path.

    /// `1 <XY> <sub> <mH> <mI> <mW> <hH> <hI> <path>`
    static let ordinaryFieldCount = 9
    /// `2 <XY> <sub> <mH> <mI> <mW> <hH> <hI> <X><score> <path>`
    static let renamedOrCopiedFieldCount = 10
    /// `u <XY> <sub> <m1> <m2> <m3> <mW> <h1> <h2> <h3> <path>`
    static let unmergedFieldCount = 11
    /// `? <path>` and `! <path>`
    static let pathOnlyFieldCount = 2

    // Field positions shared by `1`, `2` and `u` records.
    static let statusFieldIndex = 1
    static let submoduleFieldIndex = 2
    /// Position of `<X><score>` in a `2` record.
    static let scoreFieldIndex = 8

    /// Length of the `<XY>` field.
    static let statusFieldLength = 2
    /// Length of the `<sub>` field (`N...` or `S<c><m><u>`).
    static let submoduleFieldLength = 4
    static let notSubmoduleMarker = UInt8(ascii: "N")
    static let submoduleMarker = UInt8(ascii: "S")
    static let renameScoreMarker = UInt8(ascii: "R")
    static let copyScoreMarker = UInt8(ascii: "C")
    /// Largest similarity score after `R`/`C` (a percentage).
    static let maxSimilarityScore = 100
    /// Bytes allowed in the score after `R`/`C` (ASCII digits only, no sign).
    static let scoreDigits = UInt8(ascii: "0") ... UInt8(ascii: "9")

    // Header keys and special values.
    static let branchOidKey = "branch.oid"
    static let branchHeadKey = "branch.head"
    static let branchUpstreamKey = "branch.upstream"
    static let branchAheadBehindKey = "branch.ab"
    static let initialOid = "(initial)"
    static let detachedHead = "(detached)"
    static let aheadMarker: Character = "+"
    static let behindMarker: Character = "-"
    /// `branch.ab` value: `+<ahead> -<behind>`.
    static let aheadBehindFieldCount = 2
}
