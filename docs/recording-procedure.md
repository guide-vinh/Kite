# T16 — Recording Claude Code sessions (local only)

**Tóm tắt (tiếng Việt).** Bản ghi phiên Claude Code chỉ nằm trên máy của bạn, trong thư mục `recordings/` (đã được
git bỏ qua) và **không bao giờ được commit** — `make lint` và hook pre-commit sẽ chặn. Các bước: `make run-termrec`
mở bản build ghi hình riêng ("Kite TermRec"); trong Settings của bản đó kiểm tra "Kite terminal" đang bật (mặc định bật); mở một tab mới
trong một project tạm (`mktemp -d`); chạy `claude` và làm từng kịch bản bên dưới; thoát shell để kết thúc mỗi bản
ghi. Sau đó chạy `make scrub-claude` (xoá tên, e-mail, đường dẫn, token…) rồi `make replay-claude` (so sánh với
SwiftTerm, xuất báo cáo vào `recordings/claude/reports/`). Xoá hết bằng `rm -rf recordings/` và các lệnh ở cuối tài
liệu.

## What is recorded, and where
- Only the recorder build records. It is a separate app, built by `make build-termrec` into
  `build/DerivedData-termrec`, shown as **Kite TermRec**, with its own bundle id `com.kite.app.termrec` (so its own
  preferences and saved windows, separate from your normal Kite). Your normal Kite has no recorder in it at all
  (`make build` checks the binary for it).
- In that build, **every terminal tab that uses the Kite terminal engine** writes one file per session to
  `recordings/claude/raw/<UTC date-time>-<shell pid>.termrec` (mode 0600). A file holds what the shell and programs
  printed (output), what your keys and pastes sent (input), window resizes, with times. Tabs on the SwiftTerm engine
  are not recorded.
- A file stops growing at 64 MiB.

## Nothing leaves the machine, nothing is committed
- `recordings/` is in `.gitignore`.
- `scripts/check-no-tracked-recordings.sh` fails if any file under `recordings/` is tracked or staged, or if a live
  (version 2) recording is tracked anywhere. It runs in `make lint` and in the pre-commit hook (`make hooks` sets the
  hook path; it is set by `make generate`).
- The tools make no network calls. The scrub and replay steps print file names, counts and sequence kinds only;
  anything with screen text stays in `recordings/claude/`.

## 1. Start the recorder build
```
make run-termrec
```
It builds the recorder app, checks that `recordings/claude/raw` is ignored by git, creates it (mode 0700), prints where
recordings go, and opens the recorder app by its path. Your normal Kite can stay open; the two apps do not share
settings.

## 2. Switch the recorder build to the Kite terminal
In **Kite TermRec**: Settings > Shell, check that **Kite terminal** is on (it is on by default). This setting
belongs to the recorder build only. It applies to new tabs, so open a new terminal tab after switching. For the Option+Enter scenario, also
check the **Option as Meta** setting in the same group (it decides whether Option+Enter sends `ESC CR`).

## 3. Use a throwaway project
Open a folder that holds nothing private, because everything shown on screen is recorded:
```
cd "$(mktemp -d)" && git init -q && printf 'def add(a, b):\n    return a + b\n' > calc.py
```
Open that folder in Kite TermRec (File > Open). A throwaway project keeps your real code, paths and history out of
the recordings, and lets Claude Code edit a file without risk.

## 4. Record the scenarios
One recording per scenario, or a few grouped in one tab. Start each with a new tab, run `claude`, do the steps, then
end the recording cleanly: quit Claude Code (`/exit` or Ctrl+D), then `exit` the shell or close the tab, and only
then quit the app. A file is complete only when it ends with its `end` line; a recording cut off by quitting the app
with tabs still open may lack it, and `make scrub-claude` then stops at that file ("not a valid .termrec file") —
delete it and record that scenario again.

Scenarios (spec `docs/spec/terminal-emulator.md`, Test strategy C):
1. **Start**: run `claude`, wait for the prompt.
2. **Ask a question**: a short one, e.g. "what does calc.py do?".
3. **Streaming answer with a code block**: ask for a small example function.
4. **Edit a file**: ask it to add a `sub` function to `calc.py`.
5. **Permission prompt**: accept one edit, reject another.
6. **Esc interrupt**: press Esc while an answer streams.
7. **Slash menu**: type `/`, move through the menu, close it.
8. **Shift+Enter and Option+Enter newline**: type a two-line prompt with Shift+Enter, then another with Option+Enter.
9. **Long paste**: paste a few hundred lines of harmless text (for example `seq 1 500` output copied from another tab).
10. **Long output**: ask for a long listing, e.g. "print the numbers 1 to 300, one per line".
11. **Resize while streaming**: resize the window (or the split) while an answer streams.
12. **Light and dark**: switch macOS appearance once; run Claude Code's `/theme` and pick another theme.
13. **`/clear`**, then **exit** (`/exit`).

Do not type real secrets, tokens or personal data during the recordings. If something private appeared on screen
anyway, delete that file from `recordings/claude/raw/`.

## 5. Scrub
```
make scrub-claude
```
For every file in `recordings/claude/raw/`, it replaces your account name, full name and each of its words, host name,
home folder path, every e-mail address, user folder names in paths, tokens and keys (`sk-ant-…`, `sk-…`, GitHub,
AWS, Slack, `Bearer …`, PEM private keys, long mixed random-looking strings) with `x` of the same screen width. It then
checks that the escape-sequence structure did not change and re-checks the result. It writes
`recordings/claude/scrubbed/<same name>` (mode 0600). On any problem it stops, names the file, and writes nothing for
it.

Extra words to scrub (a client or project name, a colleague's name): put them in
`recordings/claude/extra-secrets.txt`, one per line (`#` starts a comment). The file stays in the ignored folder.

Without recordings, the target fails with a message pointing here.

## 6. Replay and read the reports
```
make replay-claude
```
For every scrubbed file it re-checks that the file is scrubbed (an unscrubbed file is refused), replays it into Kite's
terminal and into SwiftTerm, and writes `recordings/claude/reports/<name>.txt` (mode 0600). The console shows, per
recording, the counts of differences per category (screen, text, attributes, cursor, modes, replies), whether Kite's
replay is self-consistent, and the **decision paragraph**: whether Claude Code pushed kitty keyboard flags, queried
them, set modifyOtherKeys, and how Shift+Enter / Option+Enter arrived (CR, ESC CR, `CSI 13;2 u`, `CSI 27;2;13 ~`).
The report files contain screen text; they never leave `recordings/`. Differences do not fail the target: each one is
judged later against public xterm behaviour, SwiftTerm is not the reference.

## 7. Delete everything
Run these yourself when you are done:
```
rm -rf recordings/
defaults delete com.kite.app.termrec
rm -rf ~/Library/Saved\ Application\ State/com.kite.app.termrec.savedState
rm -rf build/DerivedData-termrec
```
The first removes all recordings, scrubbed files and reports; the next two remove the recorder build's preferences
and saved windows (your normal Kite, `com.kite.app`, is not touched); the last removes the recorder build itself.
