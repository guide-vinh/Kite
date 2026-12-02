import CoreKit

extension ChatTranscriptBuilder {
    /// Records the line in the `parentUuid` chain; false for a line already seen (a duplicate). A user or assistant
    /// line whose parent is an earlier line of the shown branch (not its end) is a rewind: the items of the lines
    /// after that parent are removed (design §11). A parent that is not on the shown branch (a side record such as a
    /// turn duration, or a line before the read start) is not a rewind.
    mutating func trackChain(_ context: ChatLineContext) -> Bool {
        guard let uuid = context.line.uuid else {
            return true
        }
        guard parents[uuid] == nil else {
            return false
        }
        let parent = context.line.parentUuid
        parents[uuid] = parent ?? ""
        guard ["user", "assistant"].contains(context.line.type) else {
            return true
        }
        if let parent, let leaf, parent != leaf, parents[parent] != nil {
            abandonBranch(from: leaf, backTo: parent)
        }
        leaf = uuid
        return true
    }

    private mutating func abandonBranch(from leaf: String, backTo forkPoint: String) {
        var abandoned: [String] = []
        var line = leaf
        while line != forkPoint {
            guard abandoned.count < ChatTranscriptLimits.rewindSearchMaxLines,
                  let parent = parents[line], !parent.isEmpty
            else {
                return
            }
            abandoned.append(line)
            line = parent
        }
        let ids = abandoned.flatMap { itemsByLine.removeValue(forKey: $0) ?? [] }
        openText = nil
        remove(Set(ids))
    }
}
