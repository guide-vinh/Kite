# lldb script: HIServices' end-of-drag functions as they are on this macOS
import lldb
def __lldb_init_module(d, _):
    for f in ("CoreDragGestureChanged", "CallTrackingEndedProc", "CoreDragEndDragging", "FinishEndDragging", "DragInfoCleanKeyFocus", "EndDragInApplication"):
        o = lldb.SBCommandReturnObject(); d.GetCommandInterpreter().HandleCommand(f"disassemble -n {f}", o); print(o.GetOutput())
