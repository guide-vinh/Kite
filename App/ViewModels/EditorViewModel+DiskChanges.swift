import CoreKit
import EditorKit
import Foundation

/// Changes made to the open file by other programs (Claude Code edits files constantly).
///
/// A file system event for the open file's folder (or a rescan), or the app becoming active, compares the file's
/// fingerprint with the one the editor holds:
/// - equal → nothing (this also covers the editor's own save, whose fingerprint is stored);
/// - gone → the "deleted on disk" notice (the text is kept; Save is disabled);
/// - changed while clean → reloaded silently, keeping the selection and scroll position; if the user types while
///   the disk copy loads, nothing is replaced and the banner asks instead;
/// - changed while dirty → the "changed on disk" banner: Reload or Keep Mine. Save is disabled until one is chosen.
extension EditorViewModel {
    /// Checks the open file when `event` touches its folder or asks for a rescan; other events are ignored.
    func handle(_ event: FileChangeEvent) async {
        guard let document else {
            return
        }
        let folder = DirectoryKey(document.url.deletingLastPathComponent())
        guard event.requiresRescan || event.directories.contains(where: { DirectoryKey($0) == folder }) else {
            return
        }
        await checkDisk()
    }

    /// Compares the open file with its disk copy and reacts (see the type comment). While a save is writing, the
    /// check is deferred until the save has stored the new fingerprint.
    func checkDisk() async {
        guard let document else {
            return
        }
        guard !isSaving else {
            needsDiskCheck = true
            return
        }
        let buffer = document.buffer
        let url = document.url
        do throws(TextFileError) {
            let fingerprint = try await service.fingerprint(of: url)
            guard self.document?.buffer === buffer, self.document?.url == url else {
                return // Another file was opened, or this one was renamed, meanwhile.
            }
            await diskCopyChecked(fingerprint)
        } catch {
            logger.error("Could not check the open file on disk")
            errors.report(error)
        }
    }

    /// The banner's Reload: replaces the buffer with the disk copy, whatever it holds. The selection and scroll
    /// position are kept (clamped), undo is cleared, the document is clean.
    func reloadFromDisk() async {
        await reload(silentlyAfter: nil)
    }

    /// The banner's Keep Mine: hides the banner and adopts the disk copy's fingerprint, so the next save overwrites
    /// it and the same change does not ask again.
    func keepMine() {
        guard let pending = document?.pendingExternalChange else {
            return
        }
        document?.fingerprint = pending
        document?.pendingExternalChange = nil
    }

    /// The service refused a save because the disk copy changed: shows the "changed on disk" banner for the current
    /// disk copy (or the "deleted on disk" notice) instead of an error.
    func saveRefusedAsChanged(_ buffer: EditorBuffer) async {
        guard let url = document?.url else {
            return
        }
        do throws(TextFileError) {
            let fingerprint = try await service.fingerprint(of: url)
            guard document?.buffer === buffer, document?.url == url else {
                return // Another file was opened, or this one moved, meanwhile.
            }
            guard let fingerprint else {
                markDeletedOnDisk()
                return
            }
            document?.pendingExternalChange = fingerprint
        } catch {
            logger.error("Could not check the open file on disk")
            errors.report(error)
        }
    }

    // MARK: Private

    /// Replaces the buffer with the disk copy (see `reloadFromDisk`). `checked` is set for the silent reload of a
    /// clean document (the disk fingerprint that triggered it): when the user typed while the copy was loading, or
    /// the buffer is dirty by then, nothing is replaced and the "changed on disk" banner asks instead.
    private func reload(silentlyAfter checked: FileFingerprint?) async {
        guard let document else {
            return
        }
        let buffer = document.buffer
        let url = document.url
        let changeCount = buffer.changeCount
        do throws(TextFileError) {
            let result = try await service.load(url, limits: Limits.textFiles)
            guard self.document?.buffer === buffer, self.document?.url == url else {
                return
            }
            if let checked, buffer.changeCount != changeCount || buffer.isDirty {
                var fingerprint = checked
                if case let .text(snapshot) = result {
                    fingerprint = snapshot.fingerprint
                }
                self.document?.pendingExternalChange = fingerprint
                return
            }
            reloaded(result, into: buffer)
        } catch .notFound {
            guard self.document?.buffer === buffer, self.document?.url == url else { return }
            markDeletedOnDisk()
        } catch {
            logger.error("Could not reload the open file from disk")
            errors.report(error)
        }
    }

    private func diskCopyChecked(_ fingerprint: FileFingerprint?) async {
        guard let document else {
            return
        }
        guard let fingerprint else {
            markDeletedOnDisk()
            return
        }
        if document.isDeletedOnDisk {
            self.document?.isDeletedOnDisk = false
        }
        guard fingerprint != document.fingerprint, fingerprint != document.pendingExternalChange else {
            return
        }
        if document.buffer.isDirty {
            self.document?.pendingExternalChange = fingerprint
        } else {
            await reload(silentlyAfter: fingerprint)
        }
    }

    private func markDeletedOnDisk() {
        document?.isDeletedOnDisk = true
        document?.pendingExternalChange = nil
    }

    /// Applies a reload: text replaces the buffer's contents in place (same buffer, so the view keeps its
    /// selection); a file that became binary or too large turns into its notice.
    private func reloaded(_ result: TextFileLoadResult, into buffer: EditorBuffer) {
        guard let url = document?.url, case let .text(snapshot) = result else {
            if let url = document?.url {
                apply(result, for: url)
            }
            return
        }
        buffer.replaceAll(with: snapshot.text)
        document?.format = snapshot.format
        document?.fingerprint = snapshot.fingerprint
        document?.readOnlyReason = snapshot.readOnlyReason
        document?.isDeletedOnDisk = false
        document?.pendingExternalChange = nil
        logger.debug("Reloaded \(url.path(percentEncoded: false), privacy: .private) from disk")
    }
}
