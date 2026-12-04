import CoreKit
import Foundation

/// Save of an open file that was deleted on disk: the "deleted on disk" bar's Save (and File > Save, and Save in the
/// close question) writes the editor's text as a new file at the same path, as other editors do.
extension EditorViewModel {
    /// Writes `document` as a new file. Returns whether it was written. When a file is already there again (another
    /// program recreated it meanwhile) nothing is written and the disk check after the save shows its state (the
    /// "changed on disk" banner while dirty); other failures go to the banner and the document stays as it was.
    func recreate(_ document: EditorDocument) async -> Bool {
        let buffer = document.buffer
        let changeCount = buffer.changeCount
        let text = buffer.text
        do throws(TextFileError) {
            let fingerprint = try await service.create(text, at: document.url, format: document.format)
            guard self.document?.buffer === buffer else {
                return true // Another file was opened meanwhile; this one is written.
            }
            self.document?.fingerprint = fingerprint
            self.document?.isDeletedOnDisk = false
            self.document?.pendingExternalChange = nil
            buffer.markSaved(changeCount: changeCount, text: text)
            return true
        } catch .changedOnDisk {
            logger.info("Recreate refused: a file is at the open file's path again")
            needsDiskCheck = true // Run by `save()` once `isSaving` is cleared.
            return false
        } catch {
            logger.error("Could not recreate the open file on disk")
            errors.report(error)
            return false
        }
    }
}
