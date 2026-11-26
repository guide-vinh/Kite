import Foundation

/// The live run takes the heavy lock: it refuses unless the lock's `owner` file exists and names the given owner
/// (surrounding whitespace ignored).
public enum LockOwnerCheck {
    public static func check(ownerFileContents: String?, requestedOwner: String) -> LockState {
        let requested = requestedOwner.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !requested.isEmpty else { return .emptyOwner }
        guard let contents = ownerFileContents else { return .noLock }
        let owner = contents.trimmingCharacters(in: .whitespacesAndNewlines)
        return owner == requested ? .held : .ownedByOther(owner)
    }
}
