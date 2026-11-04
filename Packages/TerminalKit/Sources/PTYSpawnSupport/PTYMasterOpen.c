#include "PTYSpawnSupport.h"

#include <errno.h>
#include <pthread.h>
#include <stdlib.h>

/// Serializes every `posix_openpt` of this process (see `kite_pty_open_master` in the header for the measured race).
/// A process-wide lock is the point: the race is between any two opens of `/dev/ptmx` in the process, so a lock owned
/// by one Swift instance would not cover the others. It holds no state besides the lock itself.
static pthread_mutex_t master_open_lock = PTHREAD_MUTEX_INITIALIZER;

int kite_pty_open_master(int flags, int *error) {
    pthread_mutex_lock(&master_open_lock);
    int descriptor = posix_openpt(flags);
    int open_error = errno;
    pthread_mutex_unlock(&master_open_lock);
    if (descriptor < 0) {
        // A negative value is a kernel-internal code (-6 is reserved for kernel use in <sys/errno.h>) and not a
        // Darwin error number. It means "redrive the open", so it is reported as the real errno closest to that.
        *error = open_error > 0 ? open_error : EAGAIN;
        return -1;
    }
    *error = 0;
    return descriptor;
}
