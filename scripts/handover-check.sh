#!/bin/bash
# Judges a handed-over task against docs/process/handover-checklist.md (ADR 2026-12-09-a-script-judges-the-handover).
#   scripts/handover-check.sh <branch or commit> --work <task folder> [--base <ref>]      (also `make handover-check`)
# <task folder> holds BRIEF.md (the Supervisor's) and HANDBACK.md (docs/process/handback-template.md, filled in).
# <ref> is what the task must contain and is compared with; default main.
# Prints one row per id (PASS, FAIL or N/A with the reason), the N/A answers and accepted exceptions, then the verdict,
# and writes the same to <build>/handover-results/<sha>.txt, which scripts/pre-push-gate.sh asks for. <build> is the main
# checkout's build folder, as for gate-local.sh. The rules are in scripts/handover/.
# Reads hosted runs itself: from <build>/hosted/*/live-pointer-<id>, else `gh run download`. Starts no run, no app.
# Overridable for tests: KITE_GATE_BUILD_DIR (<build>), KITE_HANDOVER_TRANSCRIPTS (the folder of agent transcripts).
# Exit status: 0 when no row is FAIL, 1 when one is, 2 on bad usage.
set -uo pipefail

script_dir=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
exec python3 -I -B "$script_dir/handover/check.py" "$@"
