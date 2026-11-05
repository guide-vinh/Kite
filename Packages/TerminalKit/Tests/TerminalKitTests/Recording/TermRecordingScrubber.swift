/// Removes secrets (user name, home and temp paths, host name, environment values) from a recording without
/// changing any length, so recorded cursor positioning stays meaningful.
///
/// - Every occurrence of a secret in the **concatenated** output stream is replaced by the same number of
///   `placeholderByte`s (`x`), longest secret first; the stream is then cut back into the original event lengths. A
///   secret split across two reads is therefore caught too.
/// - Secrets are compared as UTF-8 bytes. Empty secrets and secrets shorter than
///   `RecordingLimits.minimumSecretLength` bytes are ignored: very short strings would scrub ordinary text.
/// - The header `version` is scrubbed the same way.
/// - `verify` re-checks a scrubbed recording for every secret and for user-path fragments (`/Users/`,
///   `/var/folders/`, `/private/var/`).
struct TermRecordingScrubber: Sendable {
    static let placeholderByte = UInt8(ascii: "x")
    /// Path fragments that must never appear in a recording, whatever the secret list says.
    static let forbiddenFragments = ["/Users/", "/var/folders/", "/private/var/"]

    /// The usable secrets as bytes, longest first (ties in byte order, so the result is deterministic).
    let secrets: [[UInt8]]

    init(secrets: [String]) {
        let usable = Set(secrets.map { Array($0.utf8) }.filter { $0.count >= RecordingLimits.minimumSecretLength })
        self.secrets = usable.sorted { left, right in
            left.count == right.count ? left.lexicographicallyPrecedes(right) : left.count > right.count
        }
    }

    /// `bytes` with every secret occurrence replaced by placeholders of the same length.
    func scrub(_ bytes: [UInt8]) -> [UInt8] {
        var result = bytes
        var offset = 0
        while offset < bytes.count {
            if let secret = secrets.first(where: { ByteSearch.matches($0, in: bytes, at: offset) }) {
                result.replaceSubrange(
                    offset ..< offset + secret.count,
                    with: repeatElement(Self.placeholderByte, count: secret.count)
                )
                offset += secret.count
            } else {
                offset += 1
            }
        }
        return result
    }

    /// The recording with its output stream and `version` scrubbed; event times, sizes and lengths are unchanged.
    func scrub(_ recording: TermRecording) -> TermRecording {
        var scrubbed = recording
        var remaining = scrub(recording.outputBytes)[...]
        scrubbed.events = recording.events.map { event in
            guard case let .output(milliseconds, bytes) = event else {
                return event
            }
            let part = remaining.prefix(bytes.count)
            remaining = remaining.dropFirst(bytes.count)
            return .output(milliseconds: milliseconds, bytes: Array(part))
        }
        scrubbed.version = String(decoding: scrub(Array(recording.version.utf8)), as: UTF8.self)
        return scrubbed
    }

    /// Throws `unscrubbedSecret` when any secret or forbidden path fragment is still in the output or the header.
    func verify(_ recording: TermRecording) throws {
        let needles = secrets + Self.forbiddenFragments.map { Array($0.utf8) }
        let haystacks = [
            recording.outputBytes,
            Array(recording.version.utf8),
            Array(recording.program.utf8),
            Array(recording.recordedDate.utf8),
        ]
        for haystack in haystacks where needles.contains(where: { ByteSearch.contains($0, in: haystack) }) {
            throw TermRecordingError.unscrubbedSecret
        }
    }
}
