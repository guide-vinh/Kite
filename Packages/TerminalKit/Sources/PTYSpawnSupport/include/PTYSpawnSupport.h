#ifndef PTY_SPAWN_SUPPORT_H
#define PTY_SPAWN_SUPPORT_H

#include <sys/types.h>
#include <termios.h>

/// The step of `kite_pty_spawn` that failed.
typedef enum __attribute__((enum_extensibility(closed))) KitePTYSpawnStage : int {
    KitePTYSpawnStageNone = 0,
    KitePTYSpawnStagePipe = 1,
    KitePTYSpawnStageFork = 2,
    KitePTYSpawnStageSetsid = 3,
    KitePTYSpawnStageControllingTerminal = 4,
    KitePTYSpawnStageDuplicateDescriptors = 5,
    KitePTYSpawnStageChangeDirectory = 6,
    KitePTYSpawnStageExecute = 7,
} KitePTYSpawnStage;

/// Why `kite_pty_spawn` returned -1: the failing step and its `errno`.
typedef struct KitePTYSpawnFailure {
    KitePTYSpawnStage stage;
    int error;
} KitePTYSpawnFailure;

/// Opens a new PTY master with `posix_openpt(flags)`, serialized with every other call of this function in the
/// process, and returns its descriptor; on failure returns -1 and stores a positive Darwin error number in `error`.
///
/// Why serialized: on macOS, concurrent opens of `/dev/ptmx` while other PTYs (whose slaves were opened) are torn
/// down intermittently fail with `errno == -6`, a kernel-internal code that leaks to user space (T2 Fix round 2
/// measured it in a plain C program with 32 threads: about 10 failures per 9600 opens; none with the opens
/// serialized). If such a code still appears (e.g. from another process's concurrent open), it is reported as
/// `EAGAIN` so callers never see a negative errno.
int kite_pty_open_master(int flags, int *error);

/// Starts `path` as a new session leader whose controlling terminal is the PTY slave `slave_descriptor`.
///
/// The caller prepares every buffer (`argv`, `envp`, paths: NUL-terminated, arrays NULL-terminated) and keeps them
/// alive for the call. `slave_descriptor` is an open slave descriptor of the caller (opened with `O_NOCTTY`); the
/// caller still owns and closes it.
///
/// In the child, only async-signal-safe calls run: `setsid`, `ioctl(TIOCSCTTY)`, `dup2` to fds 0/1/2, `close` of
/// every other descriptor, default signal dispositions, an empty signal mask, `chdir`, `execve`; on any failure the
/// step and `errno` are written to a close-on-exec pipe and the child calls `_exit(127)`.
///
/// Returns the child's PID once `execve` has succeeded. Returns -1 and fills `failure` when a step failed; a child
/// that failed has already been reaped.
pid_t kite_pty_spawn(
    const char *path,
    char *const argv[],
    char *const envp[],
    int slave_descriptor,
    const char *working_directory,
    KitePTYSpawnFailure *failure
);

/// Fills `settings` with the system's default terminal settings from `<sys/ttydefaults.h>` (TE-PTY-05):
/// `TTYDEF_IFLAG | IUTF8` (so the line editor's erase removes a whole UTF-8 character), `TTYDEF_OFLAG` (`ONLCR`),
/// `TTYDEF_LFLAG` (canonical mode with echo, signals), `TTYDEF_CFLAG` (`CS8`), `TTYDEF_SPEED`, and the standard
/// control characters (`CEOF`, `CINTR`, …; `VERASE = CERASE`, which is DEL, checked at compile time). Control-character
/// slots without a default are disabled (`_POSIX_VDISABLE`). Every other field is zero.
void kite_pty_default_termios(struct termios *settings);

#endif
