import CoreKit

/// An Edit's `structuredPatch` as a `ChatEditPatch`, capped at `ChatTranscriptLimits.editPatchMaxLines`. Pure.
enum ChatEditPatchConversion {
    static func patch(from hunks: [ClaudeChatPatchHunk]) -> ChatEditPatch {
        var remaining = ChatTranscriptLimits.editPatchMaxLines
        var kept: [ChatEditHunk] = []
        var isTruncated = false
        for hunk in hunks {
            guard remaining > 0 else {
                isTruncated = true
                break
            }
            let lines = Array(hunk.lines.prefix(remaining))
            isTruncated = isTruncated || lines.count < hunk.lines.count
            remaining -= lines.count
            kept.append(ChatEditHunk(
                oldStart: hunk.oldStart, oldLines: hunk.oldLines, newStart: hunk.newStart, newLines: hunk.newLines,
                lines: lines
            ))
        }
        return ChatEditPatch(hunks: kept, isTruncated: isTruncated)
    }
}
