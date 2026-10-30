# 0025 — Text file service: protocol in CoreKit, implementation in FileSystemKit
- **Status:** Accepted
- **Date:** 2026-10-30

## Context
- The user added a code viewer/editor to the scope (`../DECISIONS.md`, 2026-10-30 "Scope added by the user").
  The editor must load and save text files off the main thread, keeping encoding, BOM, line endings and permissions
  (CLAUDE.md §7: large files open read-only).
- CLAUDE.md §3: every service is a protocol in CoreKit implemented in its kit; kits do not depend on each other
  except through CoreKit protocols; `App/` is the composition root.
- Precedent: [0022](0022-file-info-service-in-corekit.md) put the file-details service in CoreKit / FileSystemKit.

## Decision
- **CoreKit (public):** `TextFileServicing` (`load(_:limits:)`, `save(_:to:format:)`, `fingerprint(of:)`), the models
  `TextEncodingKind`, `LineEnding`, `TextFileFormat`, `FileFingerprint`, `TextFileLimits`, `ReadOnlyReason`,
  `TextDocumentSnapshot`, `TextFileLoadResult`, and the error `TextFileError` (EN + VI text in the new table
  `Packages/CoreKit/Sources/CoreKit/Resources/TextFileErrors.xcstrings`).
- **FileSystemKit (public):** `FileManagerTextFileService` with pure, unit-tested helpers (`TextFileDecoder`,
  `LineEndingConverter`, `TextFileEncoder`, `AtomicFileWriter`, `FileStatus`, `TextFileErrorMapping`).
- **EditorKit** (new package) depends on CoreKit only and does no disk I/O: syntax engine now, the AppKit text view
  later. `App/AppEnvironment.swift` creates the service and passes it to the editor view model (round C).
- Save writes a temp file in the same directory and `rename(2)`s it over the target (symlinks resolved first, so the
  link is kept); the original POSIX permissions are copied, ownership best effort.

## Alternatives considered
- **Implementation in EditorKit** — rejected: EditorKit would gain disk access and duplicate the error mapping and
  temp-directory tests that FileSystemKit already has; file I/O belongs with the other disk services.
- **Implementation in App** — rejected: violates §3 (services are implemented in kits; `App/` holds the composition
  root, views and view models only) and could not be tested as a package.

## Consequences
### Positive
- All disk services live in one kit with shared test helpers; EditorKit stays UI/text processing and is testable
  without a file system.
### Negative
- The atomic `rename(2)` gives the file a new inode.
- (step 16, 2026-10-30) Extended attributes and the ACL are no longer dropped: before `rename(2)` the save copies them
  onto the temp file with `copyfile(3)` (`COPYFILE_XATTR | COPYFILE_ACL`). If the volume does not support them
  (`ENOTSUP`/`EOPNOTSUPP`, e.g. exFAT, FAT, some SMB shares) the save continues without them (such a volume could not
  hold them, so nothing is lost; logged at `.debug` without the path). Any other copy error fails the save with a
  typed `TextFileError`, the temp file is removed and the original is untouched.
### Follow-ups
- Round C wires `FileManagerTextFileService` in `AppEnvironment` with `TextFileLimits` from App `Limits`.

## Evidence
- Report [`15-editor.md`](../slp/reports/15-editor.md), "Round A": `make generate && make build && make test &&
  make lint` exit 0; FileSystemKit 74 tests, CoreKit 46, EditorKit 44.

## References
- Brief [`15-editor.md`](../slp/briefs/15-editor.md) Round A
- `../DECISIONS.md` 2026-10-30 "Scope added by the user"
- Related: [0022](0022-file-info-service-in-corekit.md), [0019](0019-string-catalogs.md)
