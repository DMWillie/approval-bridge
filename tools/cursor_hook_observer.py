#!/usr/bin/env python3
"""Passive Cursor hook observer.

Always answers Cursor with an empty JSON object, so Cursor's own permission
rules stay in charge: auto-approved calls run as before and are never forwarded.
The payload is only recorded so the bridge can describe a background
conversation that is later found waiting for a user decision.
"""
import json
import os
import sys
import tempfile
import time

SPOOL = os.path.expanduser("~/Library/Application Support/CursorPingNativeBridge/hook-spool.jsonl")
MAX_BYTES = 512 * 1024
KEEP_LINES = 120
TEXT_LIMIT = 20000

def clip(value):
    if isinstance(value, str):
        return value[:TEXT_LIMIT]
    return value

def main():
    try:
        raw = sys.stdin.read(2 * 1024 * 1024)
        payload = json.loads(raw) if raw else {}
    except Exception:
        payload = {}
    try:
        if isinstance(payload, dict):
            record = {
                "time": time.time(),
                "event": clip(payload.get("hook_event_name")),
                "conversation_id": clip(payload.get("conversation_id")),
                "generation_id": clip(payload.get("generation_id")),
                "tool_use_id": clip(payload.get("tool_use_id")),
                "tool_name": clip(payload.get("tool_name")),
                "command": clip(payload.get("command")),
                "cwd": clip(payload.get("cwd")),
                "mcp_server_name": clip(payload.get("mcp_server_name")),
                "tool_input": clip(payload.get("tool_input")),
                "workspace_roots": payload.get("workspace_roots"),
                "sandbox": payload.get("sandbox"),
                "cursor_version": clip(payload.get("cursor_version")),
                "model": clip(payload.get("model")),
            }
            directory = os.path.dirname(SPOOL)
            os.makedirs(directory, mode=0o700, exist_ok=True)
            line = json.dumps(record, ensure_ascii=False) + "\n"
            fd = os.open(SPOOL, os.O_WRONLY | os.O_CREAT | os.O_APPEND, 0o600)
            try:
                os.write(fd, line.encode("utf-8"))
            finally:
                os.close(fd)
            if os.path.getsize(SPOOL) > MAX_BYTES:
                with open(SPOOL, "r", encoding="utf-8", errors="replace") as stream:
                    lines = stream.read().splitlines()[-KEEP_LINES:]
                fd, temp = tempfile.mkstemp(dir=directory, prefix=".spool-")
                with os.fdopen(fd, "w", encoding="utf-8") as stream:
                    stream.write("\n".join(lines) + "\n")
                os.replace(temp, SPOOL)
    except Exception:
        pass
    sys.stdout.write("{}\n")
    sys.stdout.flush()

if __name__ == "__main__":
    main()
