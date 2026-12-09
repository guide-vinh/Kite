"""Tokens of an agent transcript, cache included: one count per API message (the last usage line of each message id)."""
import json
import os
from pathlib import Path

COUNTED = ("input_tokens", "output_tokens", "cache_read_input_tokens", "cache_creation_input_tokens")


def tokens_of(name, start=""):
    """The tokens used since `start` (UTC, ISO 8601; "" for all) in the one transcript called `<name>.jsonl`, else 0."""
    root = Path(os.environ.get("KITE_HANDOVER_TRANSCRIPTS") or Path.home() / ".claude" / "projects")
    files = [path for path in root.rglob("*.jsonl") if path.stem == name]
    if len(files) != 1:
        return 0
    used = {}
    with files[0].open(errors="replace") as lines:
        for line in lines:
            if '"usage"' not in line:
                continue
            try:
                entry = json.loads(line)
            except ValueError:
                continue  # the last line of a transcript that is still being written
            message = entry.get("message")
            if entry.get("timestamp", "") >= start and isinstance(message, dict) and message.get("usage"):
                used[message.get("id")] = sum(message["usage"].get(key) or 0 for key in COUNTED)
    return sum(used.values())
