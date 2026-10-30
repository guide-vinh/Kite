/// Checks a name typed for a new or renamed file or folder. Pure; shared by the app's name sheet and the file
/// operation service, so both accept and reject exactly the same names.
///
/// Rejected: empty or whitespace-only names, `.` and `..`, any `/`, `:` or NUL character, and names longer than
/// `maxByteCount` UTF-8 bytes. Accepted: spaces, any Unicode (Vietnamese, emoji) and leading dots (`.env`).
public enum FileNameValidator {
    /// The longest name APFS and HFS+ store, in UTF-8 bytes.
    public static let maxByteCount = 255
    private static let reservedNames: Set<String> = [".", ".."]
    /// `/` separates paths; `:` is shown as `/` by Finder (and is the HFS separator); NUL ends C strings.
    private static let forbiddenScalars: Set<Unicode.Scalar> = ["/", ":", "\u{0}"]

    public static func validate(_ name: String) throws(FileSystemError) {
        guard isValid(name) else {
            throw .invalidName(name)
        }
    }

    public static func isValid(_ name: String) -> Bool {
        guard !name.allSatisfy(\.isWhitespace), !reservedNames.contains(name),
              !name.unicodeScalars.contains(where: forbiddenScalars.contains)
        else {
            return false
        }
        return name.utf8.count <= maxByteCount
    }
}
