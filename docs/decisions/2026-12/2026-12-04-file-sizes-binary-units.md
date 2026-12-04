# File sizes and size limits use one byte-count style: binary units
- **Date:** 2026-12-04
- **Author:** AUDITFIX Peer (brief AUDITFIX item 5, from the AUDITBASIC audit); recorded by the same Peer

- **Context:** the read-only notice wrote the 2 MiB editing limit (`Limits.maxEditableFileSize`, 2,097,152 bytes) in
  decimal units ("larger than 2.1 MB"), the diff notice wrote the same limit in binary units ("2 MB"), and Get Info
  wrote file sizes in decimal units, as Finder does. The brief asked for one style for the limit and the size.
- **Decision:** `FileSizeText` (App/Models/FileSizeText.swift) is the one formatter, `ByteCountFormatStyle` with
  `.binary`, used by `EditorNotice`, `DiffText` and `FileDetail` (Get Info's Size). The limits are whole MiB, so
  they read as round numbers ("2 MB", "20 MB").
- **Alternatives considered:** decimal everywhere: the limits would read "2.1 MB" and "21 MB", which is what the
  audit flagged. Binary for limits only: a file over the limit could show a size in other units than the limit.
- **Consequences:** Get Info no longer matches Finder's number for the same file (1,500,000 bytes read "1.4 MB" here,
  "1.5 MB" in Finder). Other byte counts (image preview, chat, Markdown preview limit) still use their own styles;
  move them to `FileSizeText` if they are shown next to a file size or limit.
