# The file event stream does not defer the first event
- **Date:** 2026-12-26
- **Author:** Supervisor (PO: "fix xong hết rồi release")

- **Context:** the live row `treefiles/a5-busy` failed 2 of 3 on 424fdbdc: the first new file showed after about 1970 ms
  (limit 1000). The app was idle and got the event 1.6 s after the write. A small listener beside the app on the hosted
  runner, 9 rounds: with Kite's stream flags the first event came after 258 to 1066 ms, with
  `kFSEventStreamCreateFlagNoDefer` added after 61 to 78 ms, for the same writes.
- **Decision:** `FSEventStreamFactory` sets `kFSEventStreamCreateFlagNoDefer`. Later events are still gathered for
  `FileSystemTiming.streamLatency`, and the debounce of `WatchSession` is unchanged.
- **Alternatives considered:** a kqueue watch per open folder (as fast, but one open file per folder and a second source of
  events); a longer limit or an exception for the row (hides a delay the user sees).
- **Consequences:** one more callback per burst. `FSEventStreamFlagsTests` fails when the flag is removed.
