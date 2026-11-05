#include "PTYSpawnSupport.h"

#include <string.h>
#include <sys/ttydefaults.h>

/// ASCII DEL, what the Backspace key of a terminal sends. `VERASE` must be this so Backspace erases.
#define KITE_ASCII_DELETE 0x7F

_Static_assert(CERASE == KITE_ASCII_DELETE, "the system's default erase character is expected to be DEL");

void kite_pty_default_termios(struct termios *settings) {
    memset(settings, 0, sizeof *settings);
    memset(settings->c_cc, _POSIX_VDISABLE, sizeof settings->c_cc);
    settings->c_iflag = TTYDEF_IFLAG | IUTF8;
    settings->c_oflag = TTYDEF_OFLAG;
    settings->c_lflag = TTYDEF_LFLAG;
    settings->c_cflag = TTYDEF_CFLAG;
    settings->c_cc[VEOF] = CEOF;
    settings->c_cc[VEOL] = CEOL;
    settings->c_cc[VEOL2] = CEOL;
    settings->c_cc[VERASE] = CERASE;
    settings->c_cc[VWERASE] = CWERASE;
    settings->c_cc[VKILL] = CKILL;
    settings->c_cc[VREPRINT] = CREPRINT;
    settings->c_cc[VINTR] = CINTR;
    settings->c_cc[VQUIT] = CQUIT;
    settings->c_cc[VSUSP] = CSUSP;
    settings->c_cc[VDSUSP] = CDSUSP;
    settings->c_cc[VSTART] = CSTART;
    settings->c_cc[VSTOP] = CSTOP;
    settings->c_cc[VLNEXT] = CLNEXT;
    settings->c_cc[VDISCARD] = CDISCARD;
    settings->c_cc[VMIN] = CMIN;
    settings->c_cc[VTIME] = CTIME;
    settings->c_cc[VSTATUS] = CSTATUS;
    cfsetispeed(settings, TTYDEF_SPEED);
    cfsetospeed(settings, TTYDEF_SPEED);
}
