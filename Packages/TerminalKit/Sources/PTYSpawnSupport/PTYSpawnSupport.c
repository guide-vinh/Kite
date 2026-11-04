#include "PTYSpawnSupport.h"

#include <errno.h>
#include <fcntl.h>
#include <pthread.h>
#include <signal.h>
#include <sys/ioctl.h>
#include <sys/wait.h>
#include <unistd.h>

/// Exit code of a child that could not run the program (the shell convention for "command not runnable").
static const int kChildFailureExitCode = 127;
/// Indexes into the result of `pipe`.
static const int kPipeReadEnd = 0;
static const int kPipeWriteEnd = 1;
/// First descriptor after stdin, stdout and stderr.
static const int kFirstNonStandardDescriptor = STDERR_FILENO + 1;

// MARK: - Child (async-signal-safe calls only)

/// Reports the failing step to the parent and ends the child. Never returns.
static void child_fail(int report_descriptor, KitePTYSpawnStage stage) {
    KitePTYSpawnFailure failure = { stage, errno };
    ssize_t written;
    do {
        written = write(report_descriptor, &failure, sizeof failure);
    } while (written < 0 && errno == EINTR);
    _exit(kChildFailureExitCode);
}

/// Closes every descriptor from 3 up to `descriptor_limit`, except the close-on-exec report pipe.
static void child_close_other_descriptors(int descriptor_limit, int report_descriptor) {
    for (int descriptor = kFirstNonStandardDescriptor; descriptor < descriptor_limit; descriptor++) {
        if (descriptor != report_descriptor) {
            close(descriptor);
        }
    }
}

/// Every catchable signal back to its default action, then an empty mask (the parent blocked all before `fork`).
static void child_reset_signals(void) {
    struct sigaction default_action;
    default_action.__sigaction_u.__sa_handler = SIG_DFL;
    default_action.sa_flags = 0;
    sigemptyset(&default_action.sa_mask);
    for (int signal_number = 1; signal_number < NSIG; signal_number++) {
        // SIGKILL and SIGSTOP cannot be changed; sigaction fails for them, which is expected.
        sigaction(signal_number, &default_action, NULL);
    }
    sigset_t empty_mask;
    sigemptyset(&empty_mask);
    sigprocmask(SIG_SETMASK, &empty_mask, NULL);
}

static void child_run(
    const char *path,
    char *const argv[],
    char *const envp[],
    int slave_descriptor,
    const char *working_directory,
    int report_descriptor,
    int descriptor_limit
) {
    if (setsid() < 0) {
        child_fail(report_descriptor, KitePTYSpawnStageSetsid);
    }
    if (ioctl(slave_descriptor, TIOCSCTTY, 0) < 0) {
        child_fail(report_descriptor, KitePTYSpawnStageControllingTerminal);
    }
    if (dup2(slave_descriptor, STDIN_FILENO) < 0 || dup2(slave_descriptor, STDOUT_FILENO) < 0
        || dup2(slave_descriptor, STDERR_FILENO) < 0) {
        child_fail(report_descriptor, KitePTYSpawnStageDuplicateDescriptors);
    }
    child_close_other_descriptors(descriptor_limit, report_descriptor);
    child_reset_signals();
    if (chdir(working_directory) < 0) {
        child_fail(report_descriptor, KitePTYSpawnStageChangeDirectory);
    }
    execve(path, argv, envp);
    child_fail(report_descriptor, KitePTYSpawnStageExecute);
}

// MARK: - Parent

/// A pipe whose both ends are close-on-exec: a successful `execve` closes the write end, so EOF means success.
static int make_report_pipe(int descriptors[2]) {
    if (pipe(descriptors) < 0) {
        return -1;
    }
    if (fcntl(descriptors[kPipeReadEnd], F_SETFD, FD_CLOEXEC) < 0
        || fcntl(descriptors[kPipeWriteEnd], F_SETFD, FD_CLOEXEC) < 0) {
        int saved = errno;
        close(descriptors[kPipeReadEnd]);
        close(descriptors[kPipeWriteEnd]);
        errno = saved;
        return -1;
    }
    return 0;
}

/// Reads the child's failure report. Returns 1 if the child reported a failure, 0 on EOF (exec succeeded).
static int read_failure_report(int read_descriptor, KitePTYSpawnFailure *failure) {
    ssize_t count;
    do {
        count = read(read_descriptor, failure, sizeof *failure);
    } while (count < 0 && errno == EINTR);
    return count == (ssize_t)sizeof *failure ? 1 : 0;
}

static void reap_failed_child(pid_t pid) {
    int status;
    while (waitpid(pid, &status, 0) < 0 && errno == EINTR) {
    }
}

pid_t kite_pty_spawn(
    const char *path,
    char *const argv[],
    char *const envp[],
    int slave_descriptor,
    const char *working_directory,
    KitePTYSpawnFailure *failure
) {
    failure->stage = KitePTYSpawnStageNone;
    failure->error = 0;
    int report[2];
    if (make_report_pipe(report) < 0) {
        failure->stage = KitePTYSpawnStagePipe;
        failure->error = errno;
        return -1;
    }
    int descriptor_limit = getdtablesize();
    sigset_t all_signals, previous_mask;
    sigfillset(&all_signals);
    pthread_sigmask(SIG_SETMASK, &all_signals, &previous_mask);
    pid_t pid = fork();
    if (pid == 0) {
        child_run(path, argv, envp, slave_descriptor, working_directory, report[kPipeWriteEnd], descriptor_limit);
    }
    int fork_error = errno;
    pthread_sigmask(SIG_SETMASK, &previous_mask, NULL);
    close(report[kPipeWriteEnd]);
    if (pid < 0) {
        close(report[kPipeReadEnd]);
        failure->stage = KitePTYSpawnStageFork;
        failure->error = fork_error;
        return -1;
    }
    int child_failed = read_failure_report(report[kPipeReadEnd], failure);
    close(report[kPipeReadEnd]);
    if (child_failed) {
        reap_failed_child(pid);
        return -1;
    }
    return pid;
}
