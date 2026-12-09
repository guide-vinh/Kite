// DRAGCRASH, hosted only. Preloaded into an ad hoc signed Kite: reports when a drag is disposed of while HIServices is still
// inside CoreDragGestureChanged for it (the stack goes to $DRAGWATCH_OUT). DRAGWATCH_DEFER=1 puts that disposal off to the end of the call.
#include <execinfo.h>
#include <fcntl.h>
#include <pthread.h>
#include <stdio.h>
#include <stdlib.h>
#include <unistd.h>
typedef void *Drag;
typedef long (*Changed)(Drag, long, long, long, long, long, long, long, double, double, double, double);
extern long CoreDragGestureChanged(Drag, long, long, long, long, long, long, long, double, double, double, double);
extern long CoreDragDispose(Drag);
extern long CoreDragStartDraggingAsync(Drag, long, long, long, long, long, long, long, double, double, double, double);
static Drag inside, late; static int out = -1; static long changes;
static void stack(const char *what, Drag drag) {
  void *frames[70]; int n = backtrace(frames, 70);
  dprintf(out, "%s %p main %d call %ld\n", what, drag, pthread_main_np(), changes);
  dprintf(out, "FRAMES"); for (int i = 1; i < n; i++) dprintf(out, " %p", frames[i]); dprintf(out, "\n");
}
static long changed(Drag d, long a, long b, long c, long e, long f, long g, long h, double i, double j, double k, double l) {
  Drag outer = inside; inside = d; changes++;
  long r = CoreDragGestureChanged(d, a, b, c, e, f, g, h, i, j, k, l);
  inside = outer;
  if (late && late == d) { dprintf(out, "LATE DISPOSE %p\n", d); late = 0; CoreDragDispose(d); }
  return r;
}
static long dispose(Drag d) {
  if (inside && inside == d) {
    stack("DISPOSED INSIDE", d);
    if (getenv("DRAGWATCH_DEFER")) { late = d; return 0; }
  } else stack("disposed outside", d);
  return CoreDragDispose(d);
}
static long started(Drag d, long a, long b, long c, long e, long f, long g, long h, double i, double j, double k, double l) {
  dprintf(out, "started %p\n", d);
  return CoreDragStartDraggingAsync(d, a, b, c, e, f, g, h, i, j, k, l);
}
__attribute__((constructor)) static void up(void) {
  const char *p = getenv("DRAGWATCH_OUT"); out = p ? open(p, O_CREAT | O_WRONLY | O_APPEND, 0644) : 2; dprintf(out, "watching pid %d\n", getpid());
}
__attribute__((used, section("__DATA,__interpose"))) static struct { const void *new, *old; } table[] = {
  {(const void *)changed, (const void *)CoreDragGestureChanged}, {(const void *)dispose, (const void *)CoreDragDispose}, {(const void *)started, (const void *)CoreDragStartDraggingAsync}};
