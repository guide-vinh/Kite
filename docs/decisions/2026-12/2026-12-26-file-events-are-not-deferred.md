# The file event stream does not defer the first event
- **Date:** 2026-12-26
- **Author:** Supervisor (PO: "fix xong hết rồi release")

- **Context:** the live row `treefiles/a5-busy` failed 2 of 3 on 424fdbdc: the first new file showed after about 1970 ms
  (limit 1000). The app was idle and got the event 1.6 s after the write. A small listener beside the app on the hosted
  runner, 9 rounds: with Kite's stream flags the first event came after 258 to 1066 ms, with
  `kFSEventStreamCreateFlagNoDefer` added after 61 to 78 ms, for the same writes.
- **Decision:** `FSEventStreamFactory` sets `kFSEventStreamCreateFlagNoDefer`. Later events are still gathered for
  `FileSystemTiming.streamLatency`, and the debounce of `WatchSession` is unchanged.
- **Correction (same day, DIRECTWATCH):** the flag removes only the hold inside the listening process. The delay seen in
  the live row is mostly fseventsd's own: in 12 later hosted rows, with the flag set, the first event still came 71 to
  1520 ms after the write, to Kite and to an independent listener in the same millisecond. Latency 0 and
  `FSEventStreamFlushAsync` did not help either. The flag stays; the late events are answered by
  `2026-12-26-open-folders-are-watched-directly.md`, which takes up the first alternative below.
- **Alternatives considered:** a kqueue watch per open folder (as fast, but one open file per folder and a second source of
  events); a longer limit or an exception for the row (hides a delay the user sees).
- **Consequences:** one more callback per burst. `FSEventStreamFlagsTests` fails when the flag is removed.
