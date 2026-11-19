#!/bin/bash
# Terminal styling shared by scripts/release.sh and scripts/dist.sh (sourced, not run). Colors only when the stream is
# a terminal and NO_COLOR is unset (https://no-color.org); piped or CI output stays plain text, byte for byte the same
# words. The bell rings at a prompt only when stdout is a terminal.
#
#   style_steps <name> <total>     numbers the next style_step headers 1..total, labelled <name>
#   style_step <text>              stdout: blank line, then "==> <name> [n/total] <text>" (bold, colored)
#   style_ok | style_warn <text>   stdout: green success line | yellow warning line
#   style_error <text>             stderr: red error line
#   style_prompt <hint> <prompt>   stdout: blank line, "▶ <hint>" (bold), then "  <prompt>" with no newline; bell
# shellcheck shell=bash

style_colors() { [ -z "${NO_COLOR:-}" ] && [ -t "$1" ] && [ "${TERM:-}" != dumb ]; }

if style_colors 1; then
    STYLE_BOLD=$'\033[1m' STYLE_STEP=$'\033[1;36m' STYLE_OK=$'\033[1;32m' STYLE_WARN=$'\033[33m'
    STYLE_ASK=$'\033[1;35m' STYLE_RESET=$'\033[0m'
else
    STYLE_BOLD="" STYLE_STEP="" STYLE_OK="" STYLE_WARN="" STYLE_ASK="" STYLE_RESET=""
fi
if style_colors 2; then
    STYLE_ERROR=$'\033[1;31m' STYLE_ERROR_RESET=$'\033[0m'
else
    STYLE_ERROR="" STYLE_ERROR_RESET=""
fi
if [ -t 1 ]; then STYLE_BELL=$'\a'; else STYLE_BELL=""; fi

style_step_name="" style_step_total=0 style_step_index=0

style_steps() { style_step_name=$1 style_step_total=$2 style_step_index=0; }

style_step() {
    local count=""
    if [ "$style_step_total" -gt 0 ]; then
        style_step_index=$((style_step_index + 1))
        count="[$style_step_index/$style_step_total] "
    fi
    printf '\n%s==> %s%s%s%s\n' "$STYLE_STEP" "${style_step_name:+$style_step_name }" "$count" "$*" "$STYLE_RESET"
}

style_ok() { printf '%s%s%s\n' "$STYLE_OK" "$*" "$STYLE_RESET"; }
style_warn() { printf '%s%s%s\n' "$STYLE_WARN" "$*" "$STYLE_RESET"; }
style_error() { printf '%s%s%s\n' "$STYLE_ERROR" "$*" "$STYLE_ERROR_RESET" >&2; }

style_prompt() {
    printf '\n%s▶ %s%s\n%s  %s%s%s' "$STYLE_ASK" "$1" "$STYLE_RESET" "$STYLE_BELL" "$STYLE_BOLD" "$2" "$STYLE_RESET"
}
