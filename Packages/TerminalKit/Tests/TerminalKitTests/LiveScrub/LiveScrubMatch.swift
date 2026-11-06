/// One range of a byte stream that the live-recording scrubber replaces with placeholders.
struct LiveScrubMatch: Equatable, Sendable {
    var range: Range<Int>
    var pattern: LiveScrubPattern
}
